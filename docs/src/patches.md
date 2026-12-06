# Patches & Features

dwm-sky is a heavily patched build. Below is every addition on top of stock dwm.

---

## Window Management Patches

### Pertag
Each tag independently remembers its layout, master count, and master/stack sizing. Switching tags restores the previous layout for that tag.

### Cfact
Assign per-window size weights within the stack area. Windows are no longer forced to equal height.

| Keys | Action |
|------|--------|
| `Super` + `Shift` + `H` | Grow this window's slot |
| `Super` + `Shift` + `L` | Shrink this window's slot |
| `Super` + `Shift` + `O` | Reset to equal sizing |

### Movestack
Reorder windows within the stack without using the mouse.

| Keys | Action |
|------|--------|
| `Super` + `Shift` + `J` | Move window down |
| `Super` + `Shift` + `K` | Move window up |

### Window Swallowing
When a GUI application is launched from a terminal, it replaces the terminal in the layout. Closing the app brings the terminal back.

Controlled via window rules in `config.h`:
```c
{ "ghostty", NULL, NULL, 0, 0, 1, 0, -1 },  /* isterminal = 1 */
```

### Fullscreen (3-State)
Three fullscreen modes available:

| Mode | Keys | Description |
|------|------|-------------|
| True fullscreen | `Super` + `F` | Toggle fullscreen |
| Monocle / Floating | `Super` + `Space` | Toggle float/tile per window |

---

## Bar & EWMH

### Polybar Integration
The built-in dwm bar is replaced by Polybar (`~/.config/polybar/launch.sh`). dwm-sky feeds tag and window data to Polybar via EWMH atoms, and automatically selects `config.ini` on desktops or `laptop-config.ini` (battery, adapter, scroll-wheel backlight) when `/sys/class/power_supply/BAT*` is detected.

Multi-monitor support: each monitor gets its own Polybar instance. The primary monitor hosts the system tray and EWMH tag reporting.

### EWMH Compliance
Implements `_NET_WM_STATE`, `_NET_CURRENT_DESKTOP`, `_NET_NUMBER_OF_DESKTOPS`, and related atoms so external tools and taskbars work correctly.

### Window Icons
Title bar icons via `_NET_WM_ICON`. Applications that set this atom display their icon in the bar.

### Systray
A built-in system tray is compiled in. It is disabled by default when Polybar is running (to avoid duplication), but can be re-enabled in `config.h`.

---

## Visual

### Noborder
When only one window is visible on a tag, its border is automatically removed for a cleaner look. Borders return when a second window appears.

### Cursor Warp
When focus moves to a different window or monitor via focus commands, the mouse cursor warps to the center of the newly focused window (controlled by `cursorwarp` in `config.h`). Clicking workspace pills (`dwm-view`) intentionally preserves your pointer position on the bar.

---

## Live Configuration

### TOML Hotkeys, Themes & Rules (`~/.config/dwm-sky/*.toml`)
Keybindings (`hotkeys.toml`), themes (`themes.toml`), and window rules (`window-rules.toml`) are parsed at runtime. Edit and save — changes update without recompiling or restarting dwm.

---

## Scripts & Utilities

All scripts in `scripts/` (except `autostart*`) are symlinked into `~/.local/bin/` by `make install-user`:

| Script | Description |
|--------|-------------|
| `dwm-controlcenter` | Flat Rofi quick-menu (`Super`+`F1` or Polybar logo) |
| `dwm-keybinds` | Searchable keybind viewer (`Super`+`/`) |
| `dwm-screenshot` | Wrapper for `maim` + `slop` + `xclip` (`full`, `gui`, `clip`, `delay`, `menu`) |
| `dwm-record` | Screen recorder toggle (`gpu-screen-recorder` with `ffmpeg` fallback) |
| `dwm-audio` | PipeWire/Pulse volume & mute with Dunst OSD (`wpctl` / `pactl` / `amixer`) |
| `dwm-mixer` | Audio mixer launcher (`wiremix` in floating terminal, `pavucontrol` fallback) |
| `dwm-wifi` | `nmcli` Rofi Wi-Fi manager (also bound to Polybar `wlan` module) |
| `dwm-view` | EWMH workspace switcher used by Polybar numbered pills |
| `dwm-clipboard` | `copyq` modal toggle (`Super`+`V`) |
| `dwm-lock` | Screen locker (`i3lock` themed from `themes.toml`, `slock` fallback) |
| `dwm-lightdm-wall` | Rofi/CLI LightDM login wallpaper switcher (`Super`+`Ctrl`+`W`) |
| `dwm-terminal` | Auto-detects `ghostty`, `kitty`, `alacritty`, `st`, `xterm` |
| `theme-apply.sh` | Applies active theme from `themes.toml` across all apps |
| `webapp-create` / `webapp-launch` | Create and launch standalone browser web app windows |
| `autostart.sh` | Unified X11 session autostart (`~/.local/share/dwm-sky/scripts/autostart.sh`) |
| `check-deps.sh` | Checks build, X11, runtime, font, session, and backlight group deps |

---

## Multi-Monitor

Xinerama support with per-monitor Polybar bars. Tags are independent per monitor. Windows can be moved between monitors with `Super` + `Shift` + `,`/`.`.
