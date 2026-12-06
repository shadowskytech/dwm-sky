#!/bin/bash
set -e

REPO_DIR="$(CDPATH='' cd "$(dirname "$0")" && pwd)"

RED='\033[0;31m' GREEN='\033[0;32m' YELLOW='\033[1;33m' CYAN='\033[0;36m' NC='\033[0m'
info() { printf "${CYAN}[INFO]${NC} %s\n" "$1"; }
ok()   { printf "${GREEN}[OK]${NC} %s\n" "$1"; }
warn() { printf "${YELLOW}[WARN]${NC} %s\n" "$1"; }
err()  { printf "${RED}[ERROR]${NC} %s\n" "$1"; }

command -v apt-get &>/dev/null || { err "This installer requires Debian or Ubuntu (apt-get not found)."; exit 1; }

export DEBIAN_FRONTEND=noninteractive

apt_install() {
    sudo apt-get install -y --no-install-recommends "$@"
}

apt_try_install() {
    sudo apt-get install -y --no-install-recommends "$@" 2>/dev/null || true
}

echo ""
echo "╔═══════════════════════════════════════════╗"
echo "║       dwm-sky Installer (Debian)          ║"
echo "╚═══════════════════════════════════════════╝"
echo ""

# ── Update package index ─────────────────────────────────
info "Updating package lists..."
sudo apt-get update -y
ok "Package lists updated."

# ── Build dependencies (C headers & libraries) ───────────
info "Installing build dependencies (equivalent to Arch base-devel, libx11, libxft, etc.)..."
apt_install \
    build-essential \
    libx11-dev \
    libxinerama-dev \
    libxft-dev \
    libimlib2-dev \
    libx11-xcb-dev \
    libxcb1-dev \
    libxcb-res0-dev \
    libxrender-dev \
    libfontconfig1-dev \
    libfreetype6-dev

# Optional build tools & xcb util dev packages with fallbacks
apt_try_install pkg-config || apt_try_install pkgconf
apt_try_install libxcb-util-dev || apt_try_install libxcb-util0-dev
ok "Build dependencies installed."

# ── Xorg / X Server Components ───────────────────────────
info "Installing X Server components (xserver-xorg, xinit, x11-xserver-utils)..."
apt_install \
    xserver-xorg \
    xinit \
    x11-xserver-utils \
    x11-utils
ok "X server components installed."

# ── Runtime dependencies & Desktop tools ─────────────────
info "Installing runtime tools & utilities (rofi, picom, dunst, feh, etc.)..."
apt_install \
    rofi \
    picom \
    dunst \
    feh \
    maim \
    slop \
    dex \
    alsa-utils \
    i3lock \
    xss-lock \
    brightnessctl \
    xclip \
    xdotool \
    copyq \
    playerctl \
    xsettingsd \
    xdg-utils \
    ffmpeg \
    python3 \
    thunar \
    tumbler \
    thunar-archive-plugin \
    gvfs \
    pipewire \
    pavucontrol \
    network-manager \
    libnotify-bin \
    xdg-user-dirs \
    curl \
    git \
    rsync \
    unzip

# PipeWire session & PulseAudio shim (Debian 12+/Ubuntu)
apt_try_install wireplumber pipewire-pulse

# Archive manager backend for Thunar (engrampa GTK3 preferred; file-roller fallback) + RAR/7z CLI
apt_try_install engrampa || apt_try_install file-roller
apt_try_install p7zip-full unrar

# Polkit agent (mate-polkit with fallbacks)
apt_try_install mate-polkit || apt_try_install policykit-1-gnome || apt_try_install lxpolkit

# Polybar (standard in Debian 11/12 repositories)
apt_try_install polybar

# GTK / dconf backend
apt_try_install dconf-cli dconf-gsettings-backend

ok "Runtime tools installed."

# ── Terminal emulator ────────────────────────────────────
terminal=""
for t in ghostty kitty alacritty st xterm; do
    command -v "$t" &>/dev/null && { terminal="$t"; break; }
done

if [ -n "$terminal" ]; then
    ok "Terminal already installed: $terminal"
else
    info "Installing terminal emulator (alacritty / xterm)..."
    apt_try_install alacritty || apt_install xterm
    for t in ghostty kitty alacritty st xterm; do
        command -v "$t" &>/dev/null && { terminal="$t"; break; }
    done
    if [ -n "$terminal" ]; then
        ok "Terminal installed: $terminal"
    else
        warn "No supported terminal could be installed. Install alacritty, kitty, ghostty, st, or xterm, or set [vars] terminal in ~/.config/dwm-sky/hotkeys.toml."
    fi
fi

# ── Fonts ────────────────────────────────────────────────
info "Installing fonts..."
apt_try_install fonts-noto-color-emoji fonts-font-awesome

FONT_DIR="$HOME/.local/share/fonts"
mkdir -p "$FONT_DIR"

info "Downloading MesloLGS Nerd Font..."
curl -fsSL -o "$FONT_DIR/MesloLGS NF Regular.ttf" \
    "https://github.com/romkatv/powerlevel10k-media/raw/master/MesloLGS%20NF%20Regular.ttf" || true
curl -fsSL -o "$FONT_DIR/MesloLGS NF Bold.ttf" \
    "https://github.com/romkatv/powerlevel10k-media/raw/master/MesloLGS%20NF%20Bold.ttf" || true
curl -fsSL -o "$FONT_DIR/MesloLGS NF Italic.ttf" \
    "https://github.com/romkatv/powerlevel10k-media/raw/master/MesloLGS%20NF%20Italic.ttf" || true
curl -fsSL -o "$FONT_DIR/MesloLGS NF BI.ttf" \
    "https://github.com/romkatv/powerlevel10k-media/raw/master/MesloLGS%20NF%20Bold%20Italic.ttf" || true

if [ -d "$REPO_DIR/config/polybar/fonts" ]; then
    cp -r "$REPO_DIR/config/polybar/fonts/"* "$FONT_DIR/" 2>/dev/null || true
fi

# Also install system-wide so all sessions detect Meslo Nerd Font
sudo mkdir -p /usr/local/share/fonts/
sudo cp -f "$FONT_DIR"/Meslo*.ttf /usr/local/share/fonts/ 2>/dev/null || true

fc-cache -fv >/dev/null 2>&1 || true
ok "Fonts configured."

# ── Wallpapers ───────────────────────────────────────────
BG_DIR="$HOME/Pictures/backgrounds"
mkdir -p "$HOME/Pictures"
if [ ! -d "$BG_DIR" ]; then
    info "Downloading Nord backgrounds..."
    git clone --depth 1 https://github.com/ChrisTitusTech/nord-background.git "$BG_DIR" 2>/dev/null \
        && ok "Wallpapers downloaded to $BG_DIR" \
        || warn "Failed to download wallpapers. Add your own to $BG_DIR."
else
    ok "Wallpapers already present."
fi

# ── Update XDG user directories ──────────────────────────
command -v xdg-user-dirs-update &>/dev/null && xdg-user-dirs-update || true

# ── Backlight permissions (Polybar scroll wheel on laptops) ──
info "Configuring backlight udev rule and video group..."
if [ -d /etc/udev/rules.d ]; then
    printf '%s\n' 'ACTION=="add|change", SUBSYSTEM=="backlight", RUN+="/bin/chgrp video /sys/class/backlight/%k/brightness", RUN+="/bin/chmod g+w /sys/class/backlight/%k/brightness"' \
        | sudo tee /etc/udev/rules.d/90-backlight.rules >/dev/null
    sudo udevadm control --reload-rules >/dev/null 2>&1 || true
    sudo udevadm trigger -c add -s backlight >/dev/null 2>&1 || true
fi
if getent group video >/dev/null 2>&1; then
    sudo usermod -aG video "$USER" >/dev/null 2>&1 || true
    ok "Added $USER to video group (re-login to activate if newly added)."
fi

# ── Compile & Install dwm-sky ────────────────────────────
info "Building and installing dwm-sky..."
cd "$REPO_DIR"
make clean
make
sudo make install

# Ensure ~/.xinitrc is placed for startx
if [ -f "$REPO_DIR/scripts/.xinitrc" ] && [ ! -f "$HOME/.xinitrc" ]; then
    cp "$REPO_DIR/scripts/.xinitrc" "$HOME/.xinitrc"
    chmod +x "$HOME/.xinitrc"
fi

ok "dwm-sky built and installed successfully."

# ── Summary ──────────────────────────────────────────────
echo ""
echo "╔═══════════════════════════════════════════╗"
echo "║          Installation Complete!           ║"
echo "╚═══════════════════════════════════════════╝"
echo ""
echo "  • Start session from TTY with: startx"
echo "  • Or select 'dwm' from your display manager login screen"
echo ""
echo "  Default Keybinds:"
echo "    SUPER + X         Open Terminal"
echo "    SUPER + R         Rofi App Launcher"
echo "    SUPER + Q         Close Window"
echo "    SUPER + F1        Control Center"
echo "    SUPER + /         Keybinds Viewer"
echo ""
