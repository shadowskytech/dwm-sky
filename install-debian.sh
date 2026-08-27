#!/bin/bash
set -e

REPO_DIR="$(cd "$(dirname "$0")" && pwd)"

RED='\033[0;31m' GREEN='\033[0;32m' YELLOW='\033[1;33m' CYAN='\033[0;36m' NC='\033[0m'
info() { printf "${CYAN}[INFO]${NC} %s\n" "$1"; }
ok()   { printf "${GREEN}[OK]${NC} %s\n" "$1"; }
warn() { printf "${YELLOW}[WARN]${NC} %s\n" "$1"; }
err()  { printf "${RED}[ERROR]${NC} %s\n" "$1"; }

command -v apt-get &>/dev/null || { err "This installer requires Debian or Ubuntu (apt-get not found)."; exit 1; }

export DEBIAN_FRONTEND=noninteractive

echo ""
echo "╔═══════════════════════════════════════════╗"
echo "║       dwm-sky Installer (Debian)          ║"
echo "╚═══════════════════════════════════════════╝"
echo ""

# ── Update package index ─────────────────────────────────
info "Updating package lists..."
sudo apt-get update -y
ok "Package lists updated."

# ── Build dependencies ───────────────────────────────────
info "Installing build dependencies..."
sudo apt-get install -y --no-install-recommends \
    build-essential \
    pkg-config \
    libx11-dev \
    libxinerama-dev \
    libxft-dev \
    libimlib2-dev \
    libx11-xcb-dev \
    libxcb1-dev \
    libxcb-res0-dev \
    libxcb-util-dev \
    libxrender-dev \
    libfontconfig1-dev \
    libfreetype6-dev
ok "Build dependencies installed."

# ── Xorg / X Server ──────────────────────────────────────
info "Installing Xorg server components..."
sudo apt-get install -y --no-install-recommends \
    xorg \
    xinit \
    x11-xserver-utils \
    x11-utils
ok "X server components installed."

# ── Runtime dependencies ─────────────────────────────────
info "Installing runtime tools & utilities..."
sudo apt-get install -y --no-install-recommends \
    rofi \
    picom \
    dunst \
    feh \
    flameshot \
    dex \
    alsa-utils \
    slock \
    xss-lock \
    brightnessctl \
    xclip \
    thunar \
    tumbler \
    gvfs \
    pipewire \
    pavucontrol \
    network-manager-gnome \
    libnotify-bin \
    mate-polkit \
    xdg-user-dirs \
    polybar \
    curl \
    git \
    rsync \
    unzip \
    dconf-gsettings-backend || true
ok "Runtime dependencies installed."

# ── Terminal emulator ────────────────────────────────────
terminal=""
for t in ghostty kitty alacritty st xterm; do
    command -v "$t" &>/dev/null && { terminal="$t"; break; }
done

if [ -n "$terminal" ]; then
    ok "Terminal already installed: $terminal"
else
    info "Installing Alacritty terminal..."
    sudo apt-get install -y alacritty || sudo apt-get install -y xterm
fi

# ── Fonts ────────────────────────────────────────────────
info "Installing fonts..."
sudo apt-get install -y fonts-noto-color-emoji fonts-font-awesome || true

FONT_DIR="$HOME/.local/share/fonts"
mkdir -p "$FONT_DIR"

info "Downloading Meslo Nerd Font..."
curl -fsSL -o "$FONT_DIR/MesloLGS NF Regular.ttf" \
    "https://github.com/romkatv/powerlevel10k-media/raw/master/MesloLGS%20NF%20Regular.ttf" || true
curl -fsSL -o "$FONT_DIR/MesloLGS NF Bold.ttf" \
    "https://github.com/romkatv/powerlevel10k-media/raw/master/MesloLGS%20NF%20Bold.ttf" || true

if [ -d "$REPO_DIR/config/polybar/fonts" ]; then
    cp -r "$REPO_DIR/config/polybar/fonts/"* "$FONT_DIR/" 2>/dev/null || true
fi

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

# ── Compile & Install dwm-sky ────────────────────────────
info "Building and installing dwm-sky..."
cd "$REPO_DIR"
make clean
make
sudo make install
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
