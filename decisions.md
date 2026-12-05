# DWM-Sky Architecture Decisions

## 1. Single Source of Truth (No Stow)

- `~/git-repos/dwm-sky` is the sole authoritative repository.
- Live configs in `~/`, `~/.config/`, and `~/.local/state/copyq/` are plain files rather than Stow symlinks, so tools like `nwg-look`, CopyQ, and `theme-apply.sh` can write directly without symlink conflicts.

## 2. Non-Destructive `make install`

- `Makefile` syncs runtime data to `~/.local/share/dwm-sky/` excluding `.git/`, `release/`, and `*.o` build artifacts.
- `Makefile` seeds missing config files under `~/.config/` without overwriting existing user customizations.

## 3. Canonical Theme & Power Behavior

- `~/.config/dwm-sky/themes.toml` drives WM, Polybar, Rofi, and terminal themes via `theme-apply.sh`.
- `picom` uses `backend = "xrender"` with blur disabled for dual-core responsiveness and `override_redirect` fade disabled so `slock` does not flash on wakeup.
- Screen locking uses `xss-lock -l -- dwm-lock` (`slock`), handling both `XSS_SLEEP_LOCK_FD` suspend delays and regular idle / `loginctl lock-session` calls.
- Power menu (`~/.config/rofi/powermenu.sh`) excludes hibernation on `zram`-only systems.
