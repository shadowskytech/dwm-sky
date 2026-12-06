# Control Center

The Control Center is a flat Rofi quick-menu for theme switching, capture tools, Wi-Fi, system checks, and quick toggles.

**Open:** `Super` + `F1`, click the Polybar left logo, or run `dwm-controlcenter` from a terminal.

Navigate by hovering/clicking or typing to filter. Press `Esc` or right-click to cancel.

---

## Menu Actions

| Entry | Action |
|---|---|
| **Switch Theme** | Pick from all `[theme.*]` entries in `~/.config/dwm-sky/themes.toml` and apply live |
| **Wi-Fi Networks** | Launch `dwm-wifi` (`nmcli` Rofi manager) |
| **Screenshot** | Open `dwm-screenshot menu` (Area → Clip/File, Fullscreen, Fullscreen in 3s for Rofi/menus) |
| **Screen Record** | Open `dwm-record menu` (Start/Stop, desktop vs mic audio via `gpu-screen-recorder` / `ffmpeg`) |
| **Clipboard** | Toggle `dwm-clipboard` (`copyq` history modal) |
| **Keybindings** | Open `dwm-keybinds` searchable cheatsheet |
| **Random Wallpaper** | Pick a random image from `~/Pictures/backgrounds/` via `feh` |
| **Audio Settings** | Launch `dwm-mixer` (`wiremix` in floating terminal, or `pavucontrol` fallback) |
| **GTK Appearance** | Launch `nwg-look` |
| **Toggle Compositor** | Start or stop `picom` |
| **Restart Polybar** | Relaunch `~/.config/polybar/launch.sh` |
| **Validate Configs** | Parse `~/.config/dwm-sky/{hotkeys,themes,window-rules}.toml` with Python `tomllib` |
| **System Check (Terminal)** | Open `scripts/check-deps.sh` in your detected terminal |

---

## Running from Terminal

```bash
dwm-controlcenter
```

Uses `~/.config/rofi/themes/controlcenter.rasi` (falling back to `~/.local/share/dwm-sky/config/rofi/themes/controlcenter.rasi` or the repo checkout).
