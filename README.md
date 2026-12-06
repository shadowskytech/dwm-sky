# dwm-sky

A clean, modular X11 desktop built around a patched **dwm** window manager with live-reloading TOML configuration, unified theming, clickable Nord Polybar, and Rofi utilities.

- **Complete Handbook (Obsidian / GitHub ready):** [docs/SETUP.md](./docs/SETUP.md)
- **Topic Docs Index:** [docs/src/SUMMARY.md](./docs/src/SUMMARY.md)

## Highlights

- **Live TOML configuration** in `~/.config/dwm-sky/` (`hotkeys.toml`, `themes.toml`, `window-rules.toml`) — save and apply immediately without recompiling.
- **15 coordinated themes** (`nord`, `dracula`, `gruvbox`, `catppuccin`, `tokyonight`, `onedark`, `solarized`, `rosepine`, `everforest`, `monochrome`, plus light variants) synced across dwm, Polybar, Rofi, terminal, GTK/Qt, and greeter.
- **Patched dwm** — `pertag`, `cfact`, `movestack`, `swallow`, 3-state fullscreen, EWMH workspace compliance, Xinerama multi-monitor, and systray fallback.
- **Auto laptop/desktop Polybar** — switches between desktop and laptop layouts automatically, with clickable logo, workspace pills, PipeWire volume, `dwm-wifi` manager, and backlight scroll.
- **Integrated utilities (`~/.local/bin`)** — `dwm-controlcenter` (`Super+F1`), `dwm-keybinds` (`Super+/`), `dwm-screenshot` (`maim` + `slop` + `xclip`), `dwm-record` (`gpu-screen-recorder` / `ffmpeg`), `dwm-audio` (`wpctl`), `dwm-clipboard` (`copyq`), `dwm-wifi`, `dwm-lock`, and `webapp-create`/`webapp-launch`.

## Quick Start

### Arch Linux

```bash
git clone https://github.com/shadowskytech/dwm-sky.git
cd dwm-sky
./install.sh
```

### Debian / Ubuntu

```bash
git clone https://github.com/shadowskytech/dwm-sky.git
cd dwm-sky
./install-debian.sh
```

Verify your environment anytime with:

```bash
bash scripts/check-deps.sh
make test
```

See [docs/SETUP.md](./docs/SETUP.md) for architecture details, manual install instructions, keybindings, QEMU VM testing checklist, and troubleshooting.

---

## Origin

DWM-Sky is a personal derivative of an older version of
[Chris Titus Tech's DWM-Titus](https://github.com/ChrisTitusTech/dwm-titus).

The project has since diverged substantially from the current DWM-Titus
architecture and is maintained independently.

- DWM-Titus: Chris Titus Tech
- License: MIT ([LICENSE](./LICENSE))
