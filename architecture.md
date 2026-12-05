# DWM-Sky Architecture

## Source & Runtime Layout

- **Authoritative source repository:** `~/git-repos/dwm-sky` (`github.com/shadowskytech/dwm-sky`)
- **Installed binary & helper scripts:** `/usr/local/bin/dwm` and `/usr/local/bin/*`
- **Runtime data & fallback defaults:** `~/.local/share/dwm-sky`
- **Live user configs (regular files, no Stow symlinks):** `~/.config/`

## Session Startup & Locking

- `~/.xprofile` (display manager) / `~/.xinitrc` (`startx`): session environment & portal bootstrap
- `~/.local/share/dwm-sky/scripts/autostart.sh`:
  - `xset s 300 30` + `xset dpms 480 480 480`
  - `xsettingsd`, wallpaper (`feh`), `picom` (`xrender`, no blur), `dunst`, polkit agent, `nm-applet`, Polybar, `copyq`, `dex -a`
  - `xss-lock -l -- dwm-lock` (idle lock, `loginctl lock-session`, and sleep-delay lock before suspend)

## Theme & Appearance

- **Canonical theme database:** `~/.config/dwm-sky/themes.toml`
- **Live reload:** `dwm` watches `~/.config/dwm-sky/` via `inotify` (`hotkeys.toml`, `themes.toml`, `window-rules.toml`) and triggers `theme-apply.sh` to update Polybar, Rofi, Alacritty, Kitty, Ghostty, and `theme-env.sh`.
- **GTK / Cursor:** Managed directly in `~/.gtkrc-2.0`, `~/.config/gtk-3.0/settings.ini`, `~/.config/gtk-4.0/settings.ini`, and `~/.config/xsettingsd/xsettingsd.conf` (e.g., via `nwg-look`).
- **Qt:** `QT_QPA_PLATFORMTHEME=qt5ct:qt6ct` (`~/.config/qt6ct/qt6ct.conf`).
