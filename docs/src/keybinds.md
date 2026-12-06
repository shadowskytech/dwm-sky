# Keybindings

> Press `Super` + `/` inside dwm to open a live, searchable keybind viewer (`dwm-keybinds`).

**MODKEY** = `Super` (Windows key).

Bindings are defined in `~/.config/dwm-sky/hotkeys.toml` and reload instantly on save — no recompile needed.

---

## Launchers & Utilities

| Keys | Action |
|------|--------|
| `Super` + `R` | App launcher (rofi) |
| `Super` + `X` | Terminal (`$terminal` → `dwm-terminal`) |
| `Super` + `E` | File manager (`xdg-open .`) |
| `Super` + `B` | Browser (`dwm-default-apps open https://`) |
| `Super` + `V` | Clipboard history (`dwm-clipboard toggle`) |
| `Super` + `/` | Keybind viewer (`dwm-keybinds`) |
| `Super` + `F1` | Control Center (`dwm-controlcenter`) |
| `Super` + `Shift` + `W` | Randomize wallpaper |
| `Super` + `Ctrl` + `W` | Change LightDM wallpaper (`dwm-lightdm-wall`) |
| `Super` + `F5` | Toggle compositor (`picom`) |

## Screenshots & Screen Recording

| Keys | Action |
|------|--------|
| `Super` + `P` | Fullscreen screenshot → `~/Pictures/Screenshots/` + clipboard |
| `Super` + `Shift` + `P` | Screenshot region → file + clipboard (`maim -u -s`) |
| `Super` + `Ctrl` + `P` | Screenshot region → clipboard only |
| `Super` + `Shift` + `R` | Screen record toggle (`dwm-record toggle`) |

> To capture an open Rofi menu, use **Control Center → Screenshot → Fullscreen in 3s** or `dwm-screenshot delay 3`.

## Web Apps

| Keys | Action |
|------|--------|
| `Super` + `A` | ChatGPT |
| `Super` + `Shift` + `A` | Gemini |
| `Super` + `Shift` + `X` | X/Twitter — new post |

## Window Management

| Keys | Action |
|------|--------|
| `Super` + `J` / `K` | Focus next / previous window |
| `Super` + `Shift` + `J` / `K` | Move window down / up in stack |
| `Super` + `Return` | Promote window to master |
| `Super` + `Q` | Close window |
| `Super` + `I` / `D` | Add / remove window from master area |
| `Super` + `H` / `L` | Shrink / expand master area |
| `Super` + `Shift` + `H` / `L` / `O` | Grow / shrink / reset window cfact size |

## Layouts

| Keys | Action |
|------|--------|
| `Super` + `T` | Tiling layout |
| `Super` + `F` | Toggle fullscreen |
| `Super` + `Space` | Toggle floating for window |
| `Super` + `Shift` + `B` | Toggle bar visibility |

## Tags (Workspaces)

| Keys | Action |
|------|--------|
| `Super` + `1`–`9` | Switch to tag |
| `Super` + `Ctrl` + `1`–`9` | Also show tag alongside current |
| `Super` + `Shift` + `1`–`9` | Move window to tag |
| `Super` + `Ctrl` + `Shift` + `1`–`9` | Also show window on that tag |
| `Super` + `0` | Show all tags |
| `Super` + `Tab` | Previous tag |

## Multi-Monitor

| Keys | Action |
|------|--------|
| `Super` + `,` / `.` | Focus left / right monitor |
| `Super` + `Shift` + `,` / `.` | Send window to left / right monitor |

## Audio, Brightness & Media Keys

| Keys | Action |
|------|--------|
| `Super` + `Ctrl` + `Up` / `Down` / `M` | Volume ±5% / mute toggle (`dwm-audio`) |
| `Ctrl` + `Alt` + `Up` / `Down` | Fine volume ±1% |
| `XF86AudioRaiseVolume` / `Lower` / `Mute` / `MicMute` | Hardware volume & mic mute |
| `Super` + `Ctrl` + `X` / `C` / `Z` | Media play-pause / next / previous (`playerctl`) |
| `Super` + `Shift` + `Up` / `Down` | Brightness ±10% (`brightnessctl`) |
| `Ctrl` + `Shift` + `Up` / `Down` | Fine brightness ±1% |
| `XF86MonBrightnessUp` / `Down` | Hardware brightness keys |

## Session & Power

| Keys | Action |
|------|--------|
| `Super` + `Ctrl` + `Q` | Power menu |
| `Super` + `Ctrl` + `Shift` + `L` | Lock screen (`dwm-lock`) |
| `Super` + `Shift` + `Q` | Quit dwm |
| `Super` + `Ctrl` + `Shift` + `R` | Reboot |
| `Super` + `Ctrl` + `Shift` + `S` | Suspend |

## Mouse

| Action | Function |
|--------|----------|
| `Super` + Left drag | Move window |
| `Super` + Middle click | Toggle floating |
| `Super` + Right drag | Resize window |
| Polybar workspace pills | Switch tag (`dwm-view`) |

---

## Customizing Keybinds

Edit `~/.config/dwm-sky/hotkeys.toml` — changes take effect on save, no recompile required.

```toml
[vars]
terminal = "dwm-terminal"
webapp   = "webapp-launch"

keys = [
  { mod="SUPER SHIFT", key="f", desc="Firefox", func="spawn", exec=["firefox"] },
]
```

See comments in `hotkeys.toml` for the full list of `func` values and mouse button mappings.
