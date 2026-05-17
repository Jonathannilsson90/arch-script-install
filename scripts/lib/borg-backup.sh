#!/usr/bin/env bash
#borg-backup.sh
BORG_HOST="192.168.122.80"
BORG_USER="joni"
REPO_PATH="/srv/borg/arch-client"
REPO="${BORG_USER}@${BORG_HOST}:${REPO_PATH}"
LOG_FILE="/var/log/borg-backup.log"

# ==============================
# Exporting BORG_PASSCOMMAND
# From root/.config/borg/passphrase
# Created in Bootstrap_borg.sh
# ==============================

export BORG_PASSCOMMAND="cat /root/.config/borg/passphrase"
export PATH="/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin"
export BORG_RSH="ssh -i /root/.ssh/id_ed25519"

# ==============================
# Starting backup of /home/joni
# Logging to /var/logs/borg-backup.log
# ==============================

{
  echo "Starting borg create"
  borg create --stats \
    "${REPO}::{hostname}-{now}" \
    /home/joni \
    --exclude-caches

  echo "Pruning old archives"
  borg prune -v --list "${REPO}" \
    --keep-daily=7 \
    --keep-weekly=4 \
    --keep-monthly=6

} >>"$LOG_FILE" 2>&1
echo "Backup done"
