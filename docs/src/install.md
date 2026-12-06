# Installation

> Arch Linux (or an Arch-based distro) and Debian/Ubuntu with Xorg are supported. For the single-page end-to-end reference, see [Complete Setup Handbook](../SETUP.md).

## Quick Install (Recommended)

Clone the repository and run the automated installer for your distribution:

**Arch Linux:**
```bash
git clone https://github.com/shadowskytech/dwm-sky.git
cd dwm-sky
./install.sh
```

**Debian / Ubuntu:**
```bash
git clone https://github.com/shadowskytech/dwm-sky.git
cd dwm-sky
./install-debian.sh
```

The installer handles build/runtime dependencies, fonts, and config placement while preserving existing user configs.

## Manual Install

### 1. Dependencies

**Build:**
```bash
sudo pacman -S --needed base-devel libx11 libxft libxinerama imlib2 libxcb xcb-util freetype2 fontconfig
```

**Xorg:**
```bash
sudo pacman -S --needed xorg-server xorg-xinit xorg-xrandr xorg-xsetroot xorg-xset
```

**Runtime:**
```bash
sudo pacman -S --needed rofi picom dunst feh maim slop xclip xdotool dex mate-polkit \
  pipewire pipewire-pulse wireplumber pavucontrol alsa-utils brightnessctl slock xss-lock \
  copyq playerctl xsettingsd xdg-utils networkmanager libnotify gnome-keyring thunar \
  thunar-archive-plugin engrampa unrar 7zip ffmpeg gpu-screen-recorder python noto-fonts-emoji ttf-meslo-nerd
```

**Terminal** (pick one — `dwm-terminal` auto-detects `ghostty`, `kitty`, `alacritty`, `st`, or `xterm`):
```bash
sudo pacman -S ghostty   # or: alacritty, kitty
```

**Status bar:**
```bash
sudo pacman -S polybar
```

### 2. Clone and Build

```bash
git clone https://github.com/shadowskytech/dwm-sky.git
cd dwm-sky
make
sudo make install
```

> `make install` installs `/usr/local/bin/dwm` + `/usr/share/xsessions/dwm.desktop` and runs `make install-user` to sync `~/.local/share/dwm-sky`, copy default configs into `~/.config/` (without overwriting existing files), and symlink helper scripts into `~/.local/bin/`.

### 3. Laptop Backlight udev Rule (Optional for Laptops)

To allow Polybar scroll-wheel brightness control without `sudo`:
```bash
echo 'ACTION=="add|change", SUBSYSTEM=="backlight", RUN+="/bin/chgrp video /sys/class/backlight/%k/brightness", RUN+="/bin/chmod g+w /sys/class/backlight/%k/brightness"' | sudo tee /etc/udev/rules.d/90-backlight.rules
sudo udevadm control --reload-rules && sudo udevadm trigger -c add -s backlight
sudo usermod -aG video "$USER"
```
Log out and back in for `video` group membership to apply.

### 4. Fonts

Polybar icon fonts (`DwmSkyLogo` and icon fonts) are installed by `make install-user` into `~/.local/share/fonts/`. Manual copy if needed:
```bash
mkdir -p ~/.local/share/fonts
cp -r config/polybar/fonts/* ~/.local/share/fonts/
fc-cache -fv
```

### Automated Installer

```bash
./install.sh
```

The script handles all dependency installation, font copying, backlight `udev` rule + `video` group setup, and config placement. Verify anytime with `bash scripts/check-deps.sh`.

## Starting dwm

**Display manager** (SDDM, GDM, LightDM): log out and select **dwm** from the session list.

**startx:**
```bash
startx
```

The provided `.xinitrc` merges `~/.Xresources` and executes `dwm`; `scripts/autostart.sh` handles session setup, Polybar, and background services.

