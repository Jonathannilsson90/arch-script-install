#!/bin/bash

log "Setting up timezone, keyboard, clock and hostname"

# ==============================
# Setting up timezone, keyboard
# Clock and hostname
# ==============================

ln -sf /usr/share/zoneinfo/Europe/Stockholm /etc/localtime

hwclock --systohc

sed -i -E 's/^#(en_US\.UTF-8 UTF-8)/\1/' /etc/locale.gen

locale-gen

echo "LANG=en_US.UTF-8" >/etc/locale.conf
cat /etc/locale.conf

echo "KEYMAP=sv-latin1" >/etc/vconsole.conf
cat /etc/vconsole.conf

echo "arch4ever" >/etc/hostname
success "Timezone, keyboard, clock and hostname is now set"

# ==============================
# Setting up timezone, keyboard
# Clock and hostname
# ==============================

log "Setting up mkinitcpio.conf for relevant hooks"
# ==============================
# Setting up mkinitcpio.conf
# IMPORTANT: using sd-encrypt
# ==============================
PATH_MKINITCPIO="/etc/mkinitcpio.conf"

sed -i -E "s|^HOOKS=\(.*\)|HOOKS=(base systemd autodetect microcode modconf kms keyboard keymap sd-vconsole block sd-encrypt filesystems fsck)|" "$PATH_MKINITCPIO"

mkinitcpio -P
success "mkinitpcio is now set"

log "Installing and setting up grub"

# ==============================
# GRUB: install package
# ==============================

pacman -S grub efibootmgr --noconfirm

# ==============================
# GRUB:
# Configure encrypted root unlock
# Add rd.luks.name=<UUID>=cryptroot
# Set root=/dev/mapper/cryptroot
# ==============================

cryptsetup isLuks /dev/sda3 || {
  warn "/dev/sda3 is not a luks partition"
  exit 1
}
CRYPTROOT_UUID=$(blkid -s UUID -o value /dev/sda3)
[[ -n "$CRYPTROOT_UUID" ]] || {
  warn "Could not read UUID from /dev/sda3"
  exit 1
}
sed -i -E \
  "s|^GRUB_CMDLINE_LINUX_DEFAULT=\".*\"|GRUB_CMDLINE_LINUX_DEFAULT=\"rd.luks.name=${CRYPTROOT_UUID}=cryptroot root=/dev/mapper/cryptroot\"|" \
  /etc/default/grub

sed -i -E "s|#GRUB_ENABLE_CRYPTODISK=y|GRUB_ENABLE_CRYPTODISK=y|" /etc/default/grub

cryptsetup isLuks /dev/sdb1 || {
  warn "/dev/sdb1 is not a luks partition"
  exit 1
}

CRYPTSTORAGE_UUID=$(blkid -s UUID -o value /dev/sdb1)

[[ -n "$CRYPTSTORAGE_UUID" ]] || {
  warn "Could not read UUID from /dev/sdb1"
  exit 1
}

echo "cryptstorage UUID=${CRYPTSTORAGE_UUID} /etc/cryptkeys/storagekey luks" >>/etc/crypttab

# ==============================
# GRUB:
# Installing bootloader to EFI
# And generate config
# ==============================

grub-install --target=x86_64-efi --efi-directory=/boot/efi --bootloader-id=GRUB

grub-mkconfig -o /boot/grub/grub.cfg
success "Grub is now installed and configurated"

log "Setting up user and adding user to sudo"

# ==============================
# Installing sudo and seting up
# User: joni and root
# Adding joni to group wheel
# Adding joni to sudoers
# To make after_reboot.sh
# Non-interactive with sudo
# ==============================

pacman -S --noconfirm sudo

useradd -m -G wheel -s /bin/bash joni
echo joni:p | chpasswd
echo root:p | chpasswd

sed -i 's/^# %wheel ALL=(ALL:ALL) ALL/%wheel ALL=(ALL:ALL) ALL/' /etc/sudoers
cat >/etc/sudoers.d/joni <<EOF
joni ALL=(ALL) NOPASSWD: ALL
EOF

chmod 440 /etc/sudoers.d/joni
success "user with sudo privilages is now set"

log "Setting up systemd-networkd"

# ==============================
# Enable ssh and config
# for systemd-resolved
# ==============================

pacman -S --noconfirm openssh

systemctl enable sshd

echo "[Match]
Name=enp*

[Network]
DHCP=yes" >/etc/systemd/network/20-wired.network

systemctl enable systemd-networkd systemd-resolved

ln -sf /run/systemd/resolve/stub-resolv.conf /etc/resolv.conf

success "Network services enabled"
