# Troubleshooting

Run the dependency checker first — it covers most common issues:

```bash
bash scripts/check-deps.sh
```

Or use the [Control Center](./control-center.md) (`Super` + `F1`) → **System Check (Terminal)** or **Validate Configs**.

---

## dwm Won't Start

**Black screen / returns immediately to login:**
- Verify Xorg: `pacman -Q xorg-server xorg-xinit`
- Check `.xinitrc` exists and ends with `exec dwm`
- Run `startx` from a TTY to see error output in the terminal

**`dwm: cannot open display`:**
- You must launch dwm from a TTY, not an existing X session
- If using a display manager, ensure `dwm.desktop` is in `/usr/share/xsessions/`

---

## No Status Bar / Polybar Missing

- Install polybar: `sudo pacman -S polybar`
- Verify launch script: `ls ~/.config/polybar/launch.sh`
- Run manually: `~/.config/polybar/launch.sh`
- Check fonts: `fc-list | grep -i meslo`

**Missing icons in Polybar:**
```bash
cp -r config/polybar/fonts/* ~/.local/share/fonts/
fc-cache -fv
```

---

## Terminal Won't Open (`Super`+`X`)

- Install a supported terminal (e.g. `sudo pacman -S ghostty` or `alacritty`)
- Or set `terminal` explicitly in `~/.config/dwm-sky/hotkeys.toml`:
  ```toml
  [vars]
  terminal = "alacritty"
  ```

---

## Themes Not Applying

- Confirm `~/.config/dwm-sky/themes.toml` exists and `[active]` has a valid theme name
- Validate via Control Center → **Validate Configs** or manually reload: `kill -USR1 $(pidof dwm)`
- Run `~/.local/share/dwm-sky/scripts/theme-apply.sh` directly to inspect any errors

---

## Backlight Scroll Not Working (Laptops)

- Check `id -nG "$USER"` includes `video` (log out and back in after running the installer)
- Confirm `/etc/udev/rules.d/90-backlight.rules` exists and `/sys/class/backlight/*/brightness` is `root video` (`0664`)

---

## Keybinds Not Working

- Check `~/.config/dwm-sky/hotkeys.toml` for syntax errors via **Control Center → Validate Configs** — invalid TOML fails to load
- Verify the key name is correct (use `xev` to find X11 key names)
- If a bind still doesn't work, add it as a fallback in `config.h` and recompile

---

## Multi-Monitor Issues

- Tags not syncing across monitors: run `debug/debug_ewmh.sh`
- Polybar only on one monitor: check `~/.config/polybar/launch.sh` uses `xrandr` to detect monitors
- Cursor doesn't follow focus: verify cursor warp is enabled in `config.h` (`cursorwarp = 1`)

---

## NVIDIA / Suspend Issues

- Black screen on wake: run `scripts/nvidia-suspend-test.sh` to diagnose
- DPMS/screensaver issues: run `scripts/disable-powersaving` or add it to autostart

---

## Picom / Compositor Artifacts

Restart picom via the Control Center (**Toggle Compositor**) or:
```bash
pkill picom; picom -b
```

If artifacts persist, try disabling experimental backends in `~/.config/picom.conf`.

---

## Still Stuck?

- Open an issue: [github.com/shadowskytech/dwm-sky/issues](https://github.com/shadowskytech/dwm-sky/issues)
- Run the full check: `bash scripts/check-deps.sh`
