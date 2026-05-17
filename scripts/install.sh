#!/bin/bash

SCRIPT_DIR="$(cd -- "$(dirname -- "$0")" && pwd)"

mkdir -p "$SCRIPT_DIR/logs"
LOG_DIR="$SCRIPT_DIR/logs"

# ==============================
# Creating a cleaner logfile of
# installation.log
# ==============================

cleanup() {
  if [[ -f "$LOG_DIR"/installation.log ]]; then
    echo cleaning up installation.log into clean.log
    col -bx <"$LOG_DIR"/installation.log >"$LOG_DIR"/clean_installation.log
  fi
}

trap cleanup EXIT

# ==============================
# Asking the user for LUKS
# CRYPTPASS which will be used
# In pre_chroot.sh
# ==============================

read -rsp "LUKS passphrase: " CRYPTPASS
echo
CRYPTPASS_B64=$(printf %s "$CRYPTPASS" | base64 -w0)

# shellcheck disable=SC2087
ssh -tt -p 22 root@192.168.122.70 "bash -s" <<EOF |& tee "$LOG_DIR"/installation.log

export CRYPTPASS=$(printf %s "$CRYPTPASS_B64" | base64 -d)
$(cat "$SCRIPT_DIR/lib/common.sh")

# 1) running pre_chroot.sh
bash -s <<'PRE'
$(cat "$SCRIPT_DIR/lib/common.sh")
$(cat pre_chroot.sh)
PRE

# 2) running chroot.sh
arch-chroot /mnt /bin/bash -s <<'CHROOT'
$(cat "$SCRIPT_DIR/lib/common.sh")
$(cat chroot.sh)
CHROOT

# 3) Rebooting the system
success "Installation complete rebooting now..."
systemctl reboot

EOF
