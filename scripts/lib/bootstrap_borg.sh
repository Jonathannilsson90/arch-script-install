#!/bin/bash
#bootstrap_borg.sh
BORG_HOST="192.168.122.80"
BORG_USER="joni"
REPO_PATH="/srv/borg/arch-client"
BORG_REPO="${BORG_USER}@${BORG_HOST}:${REPO_PATH}"
PASSFILE="/root/.config/borg/passphrase"

# ==============================
# Creating dir for /root/.ssh
# Adding: known_hosts file
# Adding: permissions for root
# ==============================

sudo install -d -m 700 /root/.ssh
sudo touch /root/.ssh/known_hosts
sudo chmod 600 /root/.ssh/known_hosts

# ==============================
# Generating ssh-key
# -t: type of
# -N: Dont ask for passphrase
# -f exact filename
# ==============================

if ! sudo test -f /root/.ssh/id_ed25519; then
  sudo ssh-keygen -t ed25519 -N "" -f /root/.ssh/id_ed25519
fi

# ==============================
# Fetching Borg VM's host key
# Add it to root's known_hosts
# Preventing first-connect prompts
# And mismatched keys
# -H: hashing the key
# ==============================

sudo ssh-keyscan -H "$BORG_HOST" | sudo tee -a /root/.ssh/known_hosts >/dev/null || true

# ==============================
# Sending the public key to borg vm
# ==============================

sudo ssh-copy-id -i /root/.ssh/id_ed25519.pub "${BORG_USER}@${BORG_HOST}"

# ==============================
# Creating a .config for borg
# To store $PASSFILE
# ==============================

sudo mkdir -p /root/.config/borg

# ==============================
# Prompting user to use a passphrase
# To initalize repo for borgvm
# ==============================

if [ ! -f "${PASSFILE}" ]; then
  read -rsp "Enter passphrase for Borg repo: " PASSPHRASE
  echo
  sudo bash -c "echo '${PASSPHRASE}' > ${PASSFILE} && chmod 600 ${PASSFILE}"
  unset PASSPHRASE
else
  echo "Passfile already exists, skipping"
fi

# ==============================
# Initialzing borg repo to borgvm
# ==============================

if ! sudo borg info "${BORG_REPO}" >/dev/null 2>&1; then
  sudo borg init --encryption=repokey-blake2 "${BORG_REPO}"
fi

# ==============================
# Creating log files for backup
# ==============================

sudo touch /var/log/borg-backup.log
sudo chown root:root /var/log/borg-backup.log
sudo chmod 600 /var/log/borg-backup.log

# ==============================
# Setting up cronjob in cron.d
# Backing up every 5-minutes
# ==============================

echo "*/5 * * * * root /usr/local/sbin/borg-backup.sh" | sudo tee /etc/cron.d/borg-backup >/dev/null
sudo bash -c 'echo "" >> /etc/cron.d/borg-backup'
sudo chmod 644 /etc/cron.d/borg-backup

echo "Bootstrap complete."
