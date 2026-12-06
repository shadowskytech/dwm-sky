# dwm-sky Complete Setup & Reference Guide

> [!NOTE]
> Designed as a single self-contained handbook (viewable in **Obsidian** or on **GitHub**). For short topic pages, see [the doc index](./src/SUMMARY.md).

---

## 1. System Architecture & Where Files Live

Understanding where each part is installed saves hours when customizing or debugging:

| Component | Repo Source | Live Location | Needs `sudo make install` after edit? |
|---|---|---|---|
| **dwm binary** | `dwm.c`, `drw.c`, `tomlparser.c`, `config.h` | `/usr/local/bin/dwm` | **Yes** (`make && sudo make install`) |
| **Session entry** | `dwm.desktop` | `/usr/share/xsessions/dwm.desktop` | **Yes** (`sudo make install`) |
| **Helper scripts** | `scripts/*` (except `autostart*`) | `~/.local/bin/<script>` (symlinks to repo) | **No** (active immediately on save) |
| **Shared data / autostart** | Repo copy synced by `make install-user` | `~/.local/share/dwm-sky/` | `make install-user` (if using installed copy) |
| **Live TOML configs** | `config/{hotkeys,themes,window-rules}.toml` | `~/.config/dwm-sky/*.toml` | **No** (dwm live-reloads on save) |
| **Polybar / Rofi / X configs** | `config/polybar/`, `config/rofi/`, etc. | `~/.config/polybar/`, `~/.config/rofi/`, etc. | Edit `~/.config/...` directly (existing user files are never overwritten) |
| **Startx launcher** | `scripts/.xinitrc` | `~/.xinitrc` | Copied once if missing |

> [!TIP]
> Ensure `~/.local/bin` is on your `PATH` (standard shell profiles on Arch/Debian include it; if missing, add `export PATH="$HOME/.local/bin:$PATH"` to `~/.profile` or `~/.bash_profile`).

---

## 2. Fresh Installation

### Automated Install (Recommended)

#### Arch Linux (or Arch-based)

```bash
git clone https://github.com/shadowskytech/dwm-sky.git
cd dwm-sky
./install.sh
```

What `./install.sh` does:
1. Installs build tools (`base-devel`, X11/Xft/Xinerama/Imlib2/XCB dev libs), Xorg (or keeps existing Xlibre), and `xinit`/`xrandr`/`xsetroot`/`xset`.
2. Installs desktop runtime tools (`rofi`, `picom`, `dunst`, `feh`, `maim`, `slop`, `xclip`, `xdotool`, `dex`, `mate-polkit`, `brightnessctl`, `i3lock`, `xss-lock`, `copyq`, `playerctl`, `xsettingsd`, `xdg-utils`, `pipewire`, `pipewire-pulse`, `wireplumber`, `wiremix`, `networkmanager`, `ffmpeg`, `gpu-screen-recorder`, `python`, `thunar`, `thunar-archive-plugin`, `engrampa`, `unrar`, `7zip`, `nwg-look`, etc.).
3. Enables `NetworkManager` (skipped if `systemd-networkd` is active).
4. Installs MesloLGS Nerd Font, Noto Color Emoji, bundled `DwmSkyLogo`/icon fonts, GTK/Qt theme engines (`qt5ct`, `qt6ct`, `kvantum`, `adwaita-icon-theme`, etc.), and Nord wallpapers in `~/Pictures/backgrounds/`.
5. Configures LightDM (`slick-greeter`) if no display manager is present.
6. Writes `/etc/udev/rules.d/90-backlight.rules` and adds `$USER` to the `video` group so Polybar backlight scroll works without root.
7. Builds `dwm` as your user (`make clean && make`), then installs `/usr/local/bin/dwm` + user configs/symlinks (`sudo make install`).

#### Debian / Ubuntu

```bash
git clone https://github.com/shadowskytech/dwm-sky.git
cd dwm-sky
./install-debian.sh
```

Installs equivalent `apt` packages, `wireplumber`/`pipewire-pulse` (best-effort on older releases), `i3lock` (`dwm-lock` uses `i3lock` styled from `themes.toml`, falling back to `slock`), the backlight `udev` rule + `video` group, builds `dwm`, and runs `sudo make install`.

### Manual Arch Package Reference

If you ever want to install dependencies by hand without running `./install.sh`:

```bash
# Build + Xorg
sudo pacman -S --needed base-devel libx11 libxft libxinerama imlib2 libxcb xcb-util \
  freetype2 fontconfig xorg-server xorg-xinit xorg-xrandr xorg-xsetroot xorg-xset

# Desktop runtime
sudo pacman -S --needed rofi picom dunst feh maim slop xclip xdotool dex mate-polkit \
  pipewire pipewire-pulse wireplumber wiremix alsa-utils brightnessctl i3lock xss-lock \
  copyq playerctl xsettingsd xdg-utils xdg-user-dirs xdg-desktop-portal-gtk networkmanager \
  libnotify gnome-keyring thunar gvfs tumbler thunar-archive-plugin engrampa unrar 7zip nwg-look polybar \
  ffmpeg gpu-screen-recorder python git rsync unzip xorg-xprop

# Terminal (pick at least one)
sudo pacman -S --needed ghostty   # or alacritty / kitty / st

# Fonts + Qt/GTK theming
sudo pacman -S --needed ttf-meslo-nerd noto-fonts-emoji qt5ct qt6ct kvantum \
  gnome-themes-extra adwaita-icon-theme
```

Then build and install:

```bash
make clean && make
sudo make install
```

### QEMU Fresh Arch VM Test Checklist

Use this checklist when validating changes on a clean Arch VM (`qemu`):

- [ ] Boot fresh Arch install with Xorg + non-root user in `wheel`
- [ ] Clone repo (`git clone ... && cd dwm-sky`) and run `./install.sh`
- [ ] Verify `bash scripts/check-deps.sh` exits `0`
- [ ] Verify `/usr/local/bin/dwm` exists and `ls -la ~/.local/bin/dwm-*` points to repo `scripts/`
- [ ] Log out / reboot so `video` group takes effect; start `dwm` via LightDM or `startx`
- [ ] Test core flow: `Super+X` terminal, `Super+R` Rofi launcher, `Super+F1` Control Center, `Super+/` keybinds
- [ ] Test workspace switching: `Super+1..9` and clicking numbered workspace pills on Polybar
- [ ] Test screenshots (`Super+P`, `Super+Shift+P`, `Super+Ctrl+P`) + recording (`Super+Shift+R`) + clipboard (`Super+V`)
- [ ] Test audio (`XF86AudioRaiseVolume` / `Super+Ctrl+Up`) and brightness (`Super+Shift+Up/Down` + Polybar scroll if VM exposes backlight)
- [ ] Edit `~/.config/dwm-sky/themes.toml` (or switch theme in `Super+F1`) and verify live update across dwm, Polybar, Rofi, and terminal

---

## 3. Starting dwm & Autostart Flow

- **Display Manager (LightDM / SDDM / GDM):** Pick `dwm` from the session menu.
- **TTY (`startx`):** Run `startx` (uses `~/.xinitrc`, which exports `QT_QPA_PLATFORMTHEME=qt6ct`, merges `~/.Xresources`, and runs `exec dwm`).

When `dwm` starts, its built-in autostart executes `~/.local/share/dwm-sky/scripts/autostart.sh`:
1. Sets screen idle (`xset s 300 30`) and DPMS (`xset dpms 480 480 480`).
2. Exports `DISPLAY` and `XAUTHORITY` to systemd & D-Bus user sessions.
3. Syncs theme colors via `theme-apply.sh --no-restart` and sources `~/.config/dwm-sky/theme-env.sh`.
4. Starts `xsettingsd` (live GTK/icon/cursor XSettings), sets a random valid image wallpaper from `~/Pictures/backgrounds/`, starts `picom -b`, `dunst`, polkit agent, Polybar (`~/.config/polybar/launch.sh`), `copyq --start-server`, `xss-lock -l -- dwm-lock`, and `dex -a`.

---

## 4. Essential Keybindings

> [!TIP]
> Press `Super + /` anytime in dwm for the searchable live cheatsheet (`dwm-keybinds`, reads your `~/.config/dwm-sky/hotkeys.toml`).

`Super` = Windows key. Defaults shipped in `config/hotkeys.toml`:

### Launchers & Utilities

| Shortcut | Action |
|---|---|
| `Super + X` | Open terminal (`$terminal` → `dwm-terminal`) |
| `Super + R` | App launcher (`rofi -show drun`) |
| `Super + B` | Default browser (`dwm-default-apps open https://`) |
| `Super + E` | File manager (`xdg-open .`) |
| `Super + F1` | Control Center (`dwm-controlcenter`) |
| `Super + /` | Keybind viewer (`dwm-keybinds`) |
| `Super + V` | Clipboard history (`dwm-clipboard toggle`) |
| `Super + Shift + W` | Randomize wallpaper from `~/Pictures/backgrounds/` |
| `Super + Ctrl + W` | Change LightDM login wallpaper (`dwm-lightdm-wall`) |
| `Super + F5` | Toggle compositor (`picom`) |

### Capture (Screenshots & Recording)

| Shortcut | Action |
|---|---|
| `Super + P` | Fullscreen screenshot → `~/Pictures/Screenshots/` + clipboard |
| `Super + Shift + P` | Select region → file + clipboard (`maim -u -s`) |
| `Super + Ctrl + P` | Select region → clipboard only |
| `Super + Shift + R` | Toggle screen recording (`dwm-record toggle` → `~/Videos/Recordings/`) |

> [!NOTE]
> **Capturing an open Rofi menu / popup:** While Rofi or a right-click menu is open, X11 holds a keyboard/pointer grab, so global dwm hotkeys won't fire until Rofi closes. To screenshot Rofi itself, either open **Control Center (`Super + F1`) → Screenshot → Fullscreen in 3s (for Rofi/menus)**, or run `dwm-screenshot delay 3` in a terminal and open the menu within 3 seconds.

### Windows, Layouts, & Workspaces

| Shortcut | Action |
|---|---|
| `Super + J` / `Super + K` | Focus next / previous window |
| `Super + Shift + J` / `K` | Move window down / up in stack |
| `Super + Return` | Swap window to master |
| `Super + H` / `Super + L` | Shrink / grow master width (`setmfact`) |
| `Super + Shift + H` / `L` / `O` | Adjust / reset per-window height weight (`cfact`) |
| `Super + I` / `Super + D` | Increase / decrease master window count |
| `Super + T` | Tiling layout |
| `Super + F` | Toggle fullscreen |
| `Super + Space` | Toggle floating for window |
| `Super + Shift + B` | Toggle bar visibility |
| `Super + Q` | Close focused window |
| `Super + 1`–`9` | Switch to tag `1`–`9` |
| `Super + Shift + 1`–`9` | Move window to tag `1`–`9` |
| `Super + Ctrl + 1`–`9` | View multiple tags together |
| `Super + Ctrl + Shift + 1`–`9` | Put window on multiple tags |
| `Super + 0` / `Super + Tab` | Show all tags / previous tag |
| `Super + ,` / `Super + .` | Focus left / right monitor (`Shift` sends window) |

### Audio, Brightness, Media, & Session

| Shortcut | Action |
|---|---|
| `Super + Ctrl + Up` / `Down` / `M` | Volume ±5% / mute toggle (`dwm-audio`) |
| `Ctrl + Alt + Up` / `Down` | Fine volume ±1% (`dwm-audio`) |
| `XF86AudioRaiseVolume` / `Lower` / `Mute` / `MicMute` | Hardware media & mic keys |
| `Super + Shift + Up` / `Down` (or `XF86MonBrightness*`) | Brightness ±10% (`brightnessctl`) |
| `Ctrl + Shift + Up` / `Down` | Fine brightness ±1% (`brightnessctl`) |
| `Super + Ctrl + X` / `C` / `Z` | Media play-pause / next / previous (`playerctl`) |
| `Super + Ctrl + Q` | Rofi Power Menu |
| `Super + Ctrl + Shift + L` | Lock screen (`dwm-lock`) |
| `Super + Ctrl + Shift + S` / `R` | Suspend / Reboot |
| `Super + Shift + Q` | Quit dwm |

**Mouse bindings:** `Super` + Left-drag moves any window; `Super` + Middle-click toggles float; `Super` + Right-drag resizes any window. Clicking numbered pills in Polybar switches tags (`dwm-view`).

---

## 5. Live TOML Configuration (`~/.config/dwm-sky/`)

Edit any of these three files in `~/.config/dwm-sky/` and **save** — `dwm` watches them and reloads automatically (manual trigger if needed: `kill -USR1 $(pidof dwm)`):

1. **`hotkeys.toml`** — `[vars]` (e.g. `terminal = "dwm-terminal"`), `keys = [...]`, `tag_keys = [...]`, `buttons = [...]`.
   - Changes here require no recompile.
   - Tip: If edits stop working, check syntax via **Control Center (`Super + F1`) → Validate Configs**.
2. **`themes.toml`** — `[active] theme = "nord"`, `[appearance] borderpx = 1`, and 15 built-in `[theme.*]` palettes (`nord`, `dracula`, `gruvbox`, `catppuccin`, `tokyonight`, `onedark`, `solarized`, `rosepine`, `everforest`, `monochrome`, plus light variants).
   - Saving (or choosing **Switch Theme** in Control Center) runs `theme-apply.sh`, updating `dwm`, Polybar, Rofi, Alacritty/Kitty/Ghostty, `.Xresources`, GTK/Qt dark mode (`xsettingsd`/`dconf`), and greeters cleanly.
3. **`window-rules.toml`** — Force floating (`isfloating=1`), assign tags (`tags=2`), set monitor (`monitor=1`), or mark terminals for window swallowing (`isterminal=1`, `noswallow=1`).
   - Run `xprop | grep -E "WM_CLASS|WM_NAME"` and click a window to inspect exact `instance`, `class`, and `title`.

When changes DO require a C recompile (`make && sudo make install`):
- Editing `config.h` (e.g., changing `refresh_rate`, `cursorwarp`, fallback bar settings, or compile-time keys) or patching `dwm.c` / `tomlparser.c`.

---

## 6. Polybar & Laptop Backlight Setup

- **Auto hardware profile:** `~/.config/polybar/launch.sh` checks `/sys/class/power_supply/BAT*`:
  - **Desktop (no battery):** uses `config/polybar/themes/minimal/config.ini`.
  - **Laptop (battery present):** uses `config/polybar/themes/minimal/laptop-config.ini`, dynamically exporting `DWM_BATTERY`, `DWM_ADAPTER`, and `DWM_BACKLIGHT`.
- **Clickable bar modules:**
  - **Left logo** → opens `dwm-controlcenter` (`Super + F1`)
  - **Workspace pills** → click to switch tag (`dwm-view`)
  - **Wi-Fi (`wlan`)** → click to open `dwm-wifi` (also updates live via `nmcli`)
  - **Audio** → scroll wheel / right-click volume (`dwm-mixer` → `wiremix` or `pavucontrol`)
  - **Backlight (laptop)** → mouse wheel scrolls screen brightness
- **Why laptop backlight needs the `udev` rule:** Writing to `/sys/class/backlight/*/brightness` defaults to `root:root 0644`. Installing `/etc/udev/rules.d/90-backlight.rules` sets the sysfs node group to `video` with `0664` (`g+w`) on boot/udev events, and adding your user to the `video` group lets Polybar's scroll handler adjust brightness without `sudo`.
  - *Note on `video` group:* On multi-user systems, `video` grants access to DRI/display/media devices (which a logged-in desktop session normally already grants via `logind` ACLs); on a personal single-user workstation/laptop there is no extra risk, and it is strictly scoped to display hardware rather than giving passwordless `sudo`.

---

## 7. Updating & Maintaining the Repo

Pulling updates and refreshing user scripts/symlinks without touching your personal configs:

```bash
cd ~/git-repos/dwm-sky
git pull --ff-only
make install-user          # updates ~/.local/share/dwm-sky and ~/.local/bin symlinks (no sudo)
```

If any C source changed (`dwm.c`, `drw.c`, `tomlparser.c`, `config.def.h`):

```bash
make test                  # run tomlparser C unit tests
make && sudo make install  # recompile and update /usr/local/bin/dwm
```

Check shell scripts & dependency health anytime:

```bash
bash scripts/check-deps.sh
```

---

## 8. Troubleshooting Quick Reference

| Symptom | Fix / Check |
|---|---|
| `dwm` won't start / returns to login | Verify `pacman -Q xorg-server xorg-xinit` (or Xlibre), check `~/.xinitrc` ends with `exec dwm`, test `startx` from TTY to inspect stdout/stderr |
| No Polybar or missing icons | Run `~/.config/polybar/launch.sh` in terminal; verify fonts via `fc-list \| grep -iE 'meslo\|dwmsky'` and re-run `fc-cache -fv` |
| Backlight scroll in Polybar doesn't change brightness | Check `id -nG "$USER"` includes `video` (re-login after install), check `/etc/udev/rules.d/90-backlight.rules`, verify `ls -l /sys/class/backlight/*/brightness` shows `root video` & `-rw-rw-r--` |
| Hotkey doesn't reload after edit | Validate TOML via **Control Center → Validate Configs** or `python3 -c 'import tomllib, pathlib; tomllib.loads(pathlib.Path("~/.config/dwm-sky/hotkeys.toml").expanduser().read_text())'` |
| Screenshots or recording silent failure | Run `bash scripts/check-deps.sh` for `maim`, `slop`, `xclip`, `gpu-screen-recorder`/`ffmpeg`; inspect `/run/user/$UID/dwm-record.log` for recording errors |
| Wi-Fi menu says `nmcli` missing / inactive | Ensure `networkmanager` is installed and enabled: `sudo systemctl enable --now NetworkManager` |
| Theme doesn't update GTK/Qt tray apps | Check `xsettingsd` is running (`pgrep -a xsettingsd`) and log out/in if `.xinitrc` was just installed |
