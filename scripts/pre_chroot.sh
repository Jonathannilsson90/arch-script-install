#!/bin/bash

# ==============================
# Ensures CRYPTPASS is passed
# ==============================

if [[ -z "${CRYPTPASS:-}" ]]; then
  warn "Missing CRYPTPASS variable"
  warn "Aborting installation"
  exit 1
fi

# ==============================
# Setup for time and date
# ==============================

timedatectl set-timezone Europe/Stockholm
timedatectl

# ==============================
# Could be improved upon
# Hardcoded is not nice!
# ==============================

DISK="/dev/sda"

# ==============================
# Partition disk (GPT)
# 1. EFI  (UEFI system partition)
# 2. BOOT (Linux /boot)
# 3. ROOT (Encrypted root)
# ==============================

EFI_SIZE_MB=1024
BOOT_SIZE_MB=2048
log "Starting partioning on $DISK"

# Wipes the disk create GPT | EFI | BOOT | ROOT partitions using sfdisk
if cat <<EOF | sfdisk --wipe always "$DISK"; then
label: gpt

size=${EFI_SIZE_MB}M, type=uefi, name="EFI"
size=${BOOT_SIZE_MB}M, type=linux, name="BOOT"
type=linux, name="CRYPTROOT"
EOF
  success "Disk   $DISK is now partitioned"
  success "EFI:   ${DISK}1"
  success "BOOT:  ${DISK}2"
  success "ROOT:  ${DISK}3"
else
  warn "Failed to format $DISK"
  exit 1
fi

# Reload partition table and wait for new device nodes

partprobe "$DISK"
udevadm settle

# ==============================
# Filesystem setup
# EFI: FAT32
# BOOT: ext4
# ROOT: LUKS2 (Encryption)
# Mounts:
# /mnt via /dev/mapper/cryptroot
# /mnt/boot
# /mnt/boot/efi
# Using CRYPTPASS as key
# ==============================

CRYPTROOT_NAME="cryptroot"
CRYPTROOT_DEV="/dev/mapper/${CRYPTROOT_NAME}"

log "Formatting EFI partition"
mkfs.fat -F32 -n EFI "${DISK}1"

log "Formatting BOOT partition"
mkfs.ext4 -L BOOT "${DISK}2"

log "Setting up LUKS root"

printf '%s' "$CRYPTPASS" | cryptsetup luksFormat --batch-mode --type luks2 --key-file - "${DISK}3"

printf '%s' "$CRYPTPASS" | cryptsetup luksOpen --key-file - "${DISK}3" "${CRYPTROOT_NAME}"

if [[ ! -b "$CRYPTROOT_DEV" ]]; then
  warn "Encrypted mapper not found: $CRYPTROOT_DEV"
  exit 1
fi

log "Formatting root filesystem"
mkfs.ext4 -L ROOT "${CRYPTROOT_DEV}"

log "Mounting root fs"
mount "${CRYPTROOT_DEV}" /mnt

install -d -m 700 /mnt/etc/cryptkeys

# ==============================
# LUKS keyfile setup
# Generate 32-byte random keyfile
# Stored inside encrypted root
# ==============================

dd if=/dev/urandom of=/mnt/etc/cryptkeys/storagekey bs=1 count=32 status=none
chmod 600 /mnt/etc/cryptkeys/storagekey

cryptsetup luksAddKey "${DISK}3" /mnt/etc/cryptkeys/storagekey

mkdir -p /mnt/boot/
log "Mounting BOOT at mnt/boot"
mount "${DISK}2" /mnt/boot

mkdir -p /mnt/boot/efi
log "Mounting EFI at /boot/efi"
mount "${DISK}1" /mnt/boot/efi

log "Creating swapfile"

# ==============================
# Swapfil setup:
# Creates /mnt/swapfile (2G)
# ==============================

SWAPSIZE="2G"

fallocate -l "$SWAPSIZE" /mnt/swapfile
chmod 600 /mnt/swapfile
mkswap /mnt/swapfile
swapon /mnt/swapfile

# ==============================
# Partition disk (GPT)
# 1. STORAGE  (encrypted storage)
# ==============================

log "Partitioning storage disk"

DISK2=/dev/sdb
STORAGE_PART="${DISK2}1"
STORAGE_NAME="cryptstorage"
STORAGE_DEV="/dev/mapper/${STORAGE_NAME}"

# Wipes the disk create GPT | UEFI | ROOT partitions using sfdisk

if cat <<EOF | sfdisk --wipe always "$DISK2"; then
label: gpt

type=linux, name="STORAGE"
EOF
  success "Disk:      $DISK2 is now partitioned"
  success "Storage:   $STORAGE_PART"

else
  warn "Failed to format $DISK2"
  exit 1
fi

# Reload partition table and wait for new device nodes
partprobe "$DISK2"
udevadm settle

log "Setting up LUKS storage"

# ==============================
# Filesystem setup:
# STORAGE: ext4
# STORAGE: LUKS2 (Encryption)
# Mounts:
# /mnt/storage
# Using same CRYPTPASS as PW
# ==============================

if [[ ! -b "$STORAGE_PART" ]]; then
  warn "Storage partition not found"
  lsblk
  exit 1
fi

printf '%s' "$CRYPTPASS" | cryptsetup luksFormat --batch-mode --type luks2 --key-file - "${STORAGE_PART}"

printf '%s' "$CRYPTPASS" | cryptsetup luksAddKey --key-file - "${STORAGE_PART}" /mnt/etc/cryptkeys/storagekey

# ==============================
# Open LUKS encrypted STORAGE
# With keyfile found in:
# mnt/etc/cryptkeys/storagekey
# ==============================

cryptsetup luksOpen --key-file /mnt/etc/cryptkeys/storagekey "$STORAGE_PART" "$STORAGE_NAME"

mkfs.ext4 -L STORAGE "$STORAGE_DEV"

mkdir -p /mnt/storage
mount "$STORAGE_DEV" /mnt/storage

success "Encryption and format partitions done"

# ==============================
# Installing pacstrap base system
# into /mnt
# with keyring -K
# ==============================

log "Installing pacstrap"
if pacstrap -K /mnt base linux linux-firmware iptables-nft mkinitcpio --noconfirm; then
  success "Pacstrap successfully installed"
else
  warn "Failed to install pacstrap"
fi

log "Setting up fstab"

# ==============================
# Generate fstab in
# Writing mounted disks to
# /mnt/etc/fstab
# -U enables UUID-based mapping
# ==============================

if genfstab -U /mnt >/mnt/etc/fstab; then
  success "fstab is now generated"
else
  warn "Failed to setup fstab"
fi

cat /mnt/etc/fstab
