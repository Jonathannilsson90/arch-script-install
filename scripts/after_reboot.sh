#!/bin/bash

SCRIPT_DIR="$(cd -- "$(dirname -- "$0")" && pwd)"

mkdir -p "$SCRIPT_DIR/logs"
LOG_DIR="$SCRIPT_DIR/logs"

scp "$PWD/lib/bootstrap_borg.sh" \
  "$PWD/lib/borg-backup.sh" \
  "$PWD/lib/common.sh" \
  joni@192.168.122.70:/home/joni/

# shellcheck disable=SC2087
ssh -T -p 22 joni@192.168.122.70 "FORCE_COLOR=1 bash -s" <<'EOF' |& tee "$LOG_DIR"/post_boot.log

source ~/common.sh

log "Starting post-boot setup"

log "Setting up network"

# ==============================
# Network (systemd-networkd +resolved)
# ==============================

sudo systemctl enable --now systemd-networkd
sudo systemctl enable --now systemd-resolved

sudo ln -sf /run/systemd/resolve/resolv.conf /etc/resolv.conf

log "Testing DNS"

getent hosts proxy.golang.org >/dev/null || { warn "DNS still broken"; cat /etc/resolv.conf; exit 1; }
success "Network + DNS ready"

# ==============================
# Deskstop setup: (GNOME + GDM)
# ==============================

log "Installing gnome, microcode and gdm"
sudo pacman -S --noconfirm --needed \
locate \
intel-ucode \
gnome \
gnome-extra \
gdm \
vim
success "All packages installed"

# ==============================
# Shell setup: OhMyZsh + Starship
# ==============================

log "Setting up SV keyboard for gnome-terminal"

sudo localectl set-x11-keymap se

log "Installing starship"

sudo pacman -S git curl --noconfirm 
sudo pacman -S --needed --noconfirm git base-devel
git clone https://aur.archlinux.org/yay.git
cd yay
makepkg -si --noconfirm --needed

log "Installing nerd fonts"

yay -S ttf-firacode-nerd --noconfirm --needed

sudo pacman -S --noconfirm starship
mkdir -p ~/.config
starship preset pastel-powerline -o ~/.config/starship.toml

echo 'eval "$(starship init bash)"' >> ~/.bashrc

log "Installing ZSH and Oh-My-Zsh"

sudo pacman -S --noconfirm zsh
# Docs for setting env-variables to not make zsh default shell
# https://raw.githubusercontent.com/robbyrussell/oh-my-zsh/master/tools/install.sh

export RUNZSH=no
export CHSH=no
export KEEP_ZSHRC=yes

sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)"

sed -E -i 's|ZSH_THEME="robbyrussell"|ZSH_THEME="jonathan"|' ~/.zshrc

log "Installing Sway"

# ==============================
# Deskstop setup: (Sway)
# ==============================

sudo pacman -S --needed --noconfirm sway waybar foot swaybg

mkdir -p ~/.config/sway
cp /etc/sway/config ~/.config/sway/config

echo "exec_always waybar" >> ~/.config/sway/config

echo "input * { 
xkb_layout se
}" >> ~/.config/sway/config

sed -i -E 's|set \$mod Mod4|set \$mod Mod1|' ~/.config/sway/config  

# ==============================
# Services setup: Enable GDM
# ==============================

log "Enabling GDM"

sudo systemctl enable --now gdm
sudo systemctl set-default graphical.target

log "Installing borg"

# ==============================
# Backup setup: borgbackup
# ==============================

sudo pacman -S --needed --noconfirm borg

log "Editing scp'd files"
chmod +x ~/bootstrap_borg.sh

sudo mkdir -p /usr/local/sbin
sudo install -m 755 ~/borg-backup.sh /usr/local/sbin/borg-backup.sh
rm -f ~/borg-backup.sh

log "Installing cronie"

# ==============================
# Services setup: Enable cronie
# ==============================

sudo pacman -S --needed --noconfirm cronie
sudo systemctl enable --now cronie


log "Removing setup previliges"

# ==============================
# User setup: disable root login
# Removing joni from sudoers.d
# ==============================

sudo passwd -l root
sudo rm /etc/sudoers.d/joni
success "Post-install configuration is now complete"
rm ~/common.sh
EOF
