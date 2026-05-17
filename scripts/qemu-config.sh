#!/bin/bash

SCRIPT_DIR="$(cd -- "$(dirname -- "$0")" && pwd)"
# shellcheck source=/dev/null
source "$SCRIPT_DIR/lib/common.sh"

ISO=$1
# ==============================
#  VMs directory
# ==============================
VM_DIR="$HOME/VM/arch"

# ==============================
# To restart uncomment this line
# and run ./qemu-config.sh
# ==============================
sudo rm -rf "$VM_DIR"

# ==============================
# Checking OMVF files for
# Fedora and Debian
# ==============================

if [ -f /usr/share/OVMF/OVMF_CODE_4M.fd ]; then
  READONLY_CODE="/usr/share/OVMF/OVMF_CODE_4M.fd"
  VARS_TEMPLATE="/usr/share/OVMF/OVMF_VARS_4M.fd"
elif [ -f /usr/share/edk2/ovmf/OVMF_CODE.fd ]; then
  READONLY_CODE="/usr/share/edk2/ovmf/OVMF_CODE.fd"
  VARS_TEMPLATE="/usr/share/edk2/ovmf/OVMF_VARS.fd"
else
  echo "OVMF firmware not found!"
  exit 1
fi

DISK1="$VM_DIR/disk1.qcow2"
DISK2="$VM_DIR/disk2.qcow2"

VARS_FILE="$VM_DIR/arch_VARS_4M.ms.qcow2"

# Checking if $ISO variable is an valid .iso-file.
case "$ISO" in
*.iso) ;;
*)
  warn "Please provide a valid .iso file"
  exit 1
  ;;
esac

mkdir -p "$VM_DIR"
mkdir -p "$VM_DIR/pid"

# ==============================
# Ensure required disks exists.
# Creates disks if missing.
# ==============================
[ -e "$DISK1" ] || qemu-img create -f qcow2 "$DISK1" 30G
[ -e "$DISK2" ] || qemu-img create -f qcow2 "$DISK2" 30G

if [ ! -f "$VARS_FILE" ]; then
  if [ -f "$VARS_TEMPLATE" ]; then
    qemu-img convert -f raw -O qcow2 \
      "$VARS_TEMPLATE" "$VARS_FILE"
  else
    warn "Could not find OMVF_VARS.4M.fd on this system"
    warn "Aborting setup."
    exit 1
  fi
fi

cleanup() {
  rm -f "$VM_DIR"/VM/arch/pid/arch4ever.pid
}

trap cleanup EXIT

# ==============================
# Network setup:
# Creates a static IP
# For Arch4Ever VM
# ==============================

NET=default
MAC="52:54:00:12:34:50"
NAME="arch4ever"
IP="192.168.122.70"

if sudo virsh -c qemu:///system net-dumpxml "$NET" | grep -qi "mac='$MAC'"; then
  echo "DHCP reservation for $NAME ($MAC) already exists"
else
  sudo virsh -c qemu:///system net-update "$NET" add ip-dhcp-host \
    "<host mac='$MAC' name='$NAME' ip='$IP'/>" \
    --live --config
fi

qemu-system-x86_64 -enable-kvm -cpu host \
  -drive file="$DISK1",format=qcow2 \
  -drive file="$DISK2",format=qcow2 \
  -name "Arch4Ever" \
  -cdrom "$ISO" \
  -drive if=pflash,format=raw,readonly=on,file=$READONLY_CODE \
  -drive if=pflash,format=qcow2,file="$VARS_FILE" \
  -m 4G \
  -boot d \
  -monitor stdio \
  -machine q35 \
  -pidfile "$VM_DIR/pid/Arch4Ever.pid" \
  -netdev bridge,id=net0,br=virbr0 \
  -device virtio-net-pci,netdev=net0,mac=$MAC \
  -vnc 127.0.0.1:2 \
  -chardev socket,id=serial0,path="$VM_DIR"/serial.sock,server=on,wait=off \
  -serial chardev:serial0

# Kill process:
# kill $(cat "$HOME/VM/arch/pid/Arch4Ever-pid")
