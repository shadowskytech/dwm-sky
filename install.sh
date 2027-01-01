#!/bin/bash
set -e

REPO_DIR="$(CDPATH='' cd "$(dirname "$0")" && pwd)"
source "$REPO_DIR/scripts/dwm-utils.sh"

RED='\033[0;31m' GREEN='\033[0;32m' YELLOW='\033[1;33m' CYAN='\033[0;36m' NC='\033[0m'
info() { printf "${CYAN}[INFO]${NC} %s\n" "$1"; }
ok()   { printf "${GREEN}[OK]${NC} %s\n" "$1"; }
warn() { printf "${YELLOW}[WARN]${NC} %s\n" "$1"; }
err()  { printf "${RED}[ERROR]${NC} %s\n" "$1"; }

command -v pacman &>/dev/null || { err "This installer requires Arch Linux (pacman not found)."; exit 1; }

BG_DIR="$HOME/Pictures/backgrounds"

echo ""
echo "╔═══════════════════════════════════════════╗"
echo "║        dwm-sky Installer (Arch)         ║"
echo "╚═══════════════════════════════════════════╝"
echo ""
info "Package manager: $PKG_CMD"

# ── Build dependencies ───────────────────────────────────
info "Installing build dependencies..."
install_packages base-devel libx11 libxft libxinerama imlib2 libxcb xcb-util freetype2 fontconfig

if pacman -Qq 2>/dev/null | grep -q '^xlibre'; then
    info "Xlibre detected — skipping xorg-server."
elif ! pacman -Qi xorg-server &>/dev/null; then
    install_packages xorg-server
fi
install_packages xorg-xinit xorg-xrandr xorg-xsetroot xorg-xset
ok "Build dependencies installed."

# ── Runtime dependencies ─────────────────────────────────
info "Installing runtime dependencies..."
install_packages rofi picom dunst feh maim slop dex mate-polkit alsa-utils git unzip xclip \
    xorg-xprop xdotool thunar gvfs tumbler thunar-archive-plugin engrampa unrar 7zip xdg-user-dirs xdg-utils \
    xdg-desktop-portal-gtk pipewire pipewire-pulse wireplumber pavucontrol gnome-keyring networkmanager \
    libnotify rsync xss-lock brightnessctl i3lock copyq playerctl xsettingsd ffmpeg python
install_packages gpu-screen-recorder \
    || warn "gpu-screen-recorder skipped — dwm-record will fall back to ffmpeg."
if command -v systemctl &>/dev/null && ! systemctl is-active --quiet systemd-networkd 2>/dev/null; then
    sudo systemctl enable NetworkManager >/dev/null 2>&1 || true
fi
ok "Runtime dependencies installed."

# ── Qt / GTK theming ─────────────────────────────────────
info "Installing Qt/GTK dark-mode dependencies..."
# dconf: required for gsettings to persist GTK color-scheme changes
# qt6ct / qt5ct: QT_QPA_PLATFORMTHEME backend for Qt dark mode in standalone WMs
install_packages dconf adw-gtk-theme
install_packages qt6ct 2>/dev/null || install_packages qt5ct 2>/dev/null \
    || warn "Neither qt6ct nor qt5ct found in repos — Qt apps may not respect dark mode."
ok "Qt/GTK theming dependencies installed."

# ── Fonts ────────────────────────────────────────────────
info "Installing fonts..."
install_packages noto-fonts-emoji ttf-meslo-nerd
FONT_DIR="$HOME/.local/share/fonts"
mkdir -p "$FONT_DIR"
if [ -d "$REPO_DIR/config/polybar/fonts" ]; then
    cp -r "$REPO_DIR/config/polybar/fonts/"* "$FONT_DIR/"
    fc-cache -fv >/dev/null 2>&1
fi
ok "Fonts installed."

# ── Terminal emulator ────────────────────────────────────
terminal=""
for t in ghostty kitty alacritty st xterm; do command -v "$t" &>/dev/null && { terminal="$t"; break; }; done

if [ -n "$terminal" ]; then
    ok "Terminal already installed: $terminal"
else
    info "No supported terminal found — installing ghostty (fallback: alacritty)..."
    install_packages ghostty 2>/dev/null || install_packages alacritty 2>/dev/null || true
    for t in ghostty kitty alacritty st xterm; do command -v "$t" &>/dev/null && { terminal="$t"; break; }; done
    if [ -n "$terminal" ]; then
        ok "Terminal installed: $terminal"
    else
        warn "No supported terminal could be installed. Install ghostty, kitty, or alacritty, or set [vars] terminal in ~/.config/dwm-sky/hotkeys.toml."
    fi
fi

# ── Polybar + XDG dirs + wallpapers ──────────────────────
install_packages polybar
command -v xdg-user-dirs-update &>/dev/null && xdg-user-dirs-update

mkdir -p "$HOME/Pictures"
if [ ! -d "$BG_DIR" ]; then
    info "Downloading Nord wallpapers..."
    git clone https://github.com/ChrisTitusTech/nord-background.git "$BG_DIR" 2>/dev/null \
        && ok "Wallpapers downloaded to $BG_DIR" \
        || warn "Failed to download wallpapers. Add your own to $BG_DIR."
else
    ok "Wallpapers already present."
fi



# ── Display manager ──────────────────────────────────────
currentdm=""
for dm in lightdm sddm gdm; do command -v "$dm" &>/dev/null && { currentdm="$dm"; break; }; done

if [ -n "$currentdm" ]; then
    ok "Display manager already installed: $currentdm"
else
    info "No display manager found — installing LightDM..."
    install_packages lightdm lightdm-slick-greeter
    sudo systemctl enable lightdm
    ok "LightDM installed and enabled."
fi

# ── LightDM greeter config ───────────────────────────────
if command -v lightdm &>/dev/null; then
    info "Deploying LightDM GTK greeter config..."
    sudo make -C "$REPO_DIR/lightdm" install
    ok "LightDM config deployed."
fi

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

# ── Build & Install ──────────────────────────────────────
cd "$REPO_DIR"
make clean && make
sudo make install

# ── Done ─────────────────────────────────────────────────
echo ""
echo "╔═══════════════════════════════════════════╗"
echo "║          Installation Complete!           ║"
echo "╚═══════════════════════════════════════════╝"
echo ""
info "Detected: $DISTRO_NAME"
echo "  • Customize hotkeys, themes & rules in ~/.config/dwm-sky/*.toml (live reload)"
echo "  • Log out and select 'dwm', or start with: startx"
echo ""
echo "  SUPER+/   keybind viewer     SUPER+X  terminal"
echo "  SUPER+F1  control center     SUPER+R  app launcher (rofi)"
echo "  SUPER+Q   close window"
echo ""
echo "  Full reference: docs/src/keybinds.md or SUPER+/ in dwm"
echo ""