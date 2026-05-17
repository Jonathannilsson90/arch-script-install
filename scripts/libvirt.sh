#!/usr/bin/env bash
# https://canonical-subiquity.readthedocs-hosted.com/en/latest/reference/autoinstall-reference.html

NAME="ubse"
USER="joni"
KEYBOARD="se"
ISO="/var/lib/libvirt/images/ubuntu-24.04.3-live-server-amd64.iso"
DISK="/var/lib/libvirt/images/${NAME}.qcow2"
SEED="/var/lib/libvirt/images/${NAME}-seed.iso"

# ==============================
# Openssl asking for password
# And hashes it
# ==============================

echo "Create a password for ${USER}:"
PASS_HASH=$(openssl passwd -6)

# ==============================
# YAML file for autoinstall
# ochestration
# ==============================

cat >user-data <<EOF
#cloud-config
autoinstall:
  version: 1
  keyboard:
    layout: ${KEYBOARD}
    variant: ""
  packages:
    - borgbackup
  late-commands:
    - curtin in-target -- mkdir -p /srv/borg
    - curtin in-target -- chown 1000:1000 /srv/borg  
  identity:
    hostname: borgvm
    username: ${USER}
    password: "${PASS_HASH}"
  ssh:
    install-server: true
    allow-pw: true
EOF

# ==============================
# Inserting required meta-data
# For cloudinit
# ==============================

cat >meta-data <<EOF
instance-id: ${NAME}-001
local-hostname: ${NAME}
EOF

# ==============================
# Cloud-localds compiles:
# User-data and meta-data
# And makes it into ISO-file
# ==============================
cloud-localds -f iso "./seed.iso" "./user-data" "./meta-data"
sudo mv -f seed.iso "$SEED"

# ==============================
# Ensure required disk exists.
# Creates disk if missing.
# ==============================

if [[ ! -f "$DISK" ]]; then
  sudo qemu-img create -f qcow2 "$DISK" 30G
fi

# ==============================
# Network setup:
# Creates a static IP for
# borgvm
# ==============================

NET=default
MAC="52:54:00:12:34:70"
NAME="borgvm"
IP="192.168.122.80"

if sudo virsh -c qemu:///system net-dumpxml "$NET" | grep -qi "mac='$MAC'"; then
  echo "DHCP reservation for $NAME ($MAC) already exists"
else
  sudo virsh -c qemu:///system net-update "$NET" add ip-dhcp-host \
    "<host mac='$MAC' name='$NAME' ip='$IP'/>" \
    --live --config
fi

sudo virt-install \
  --connect qemu:///system \
  --virt-type kvm \
  --name "$NAME" \
  --memory 4000 \
  --vcpus 2 \
  --os-variant ubuntu24.04 \
  --disk "path=$DISK,bus=virtio,format=qcow2" \
  --cdrom "$ISO" \
  --disk "path=$SEED,device=cdrom" \
  --network network=default,model=virtio,mac=52:54:00:12:34:70 \
  --console pty,target_type=serial \
  --graphics vnc,listen=127.0.0.1,port=5903 \
  --noautoconsole

# ==============================
# Cleaning up meta-data
# And user-data
# ==============================

sudo rm meta-data
sudo rm user-data
