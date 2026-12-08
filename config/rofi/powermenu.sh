#!/usr/bin/env bash
# powermenu.sh — Simple Rofi power menu for dwm-sky (no hibernation)
# Used by Polybar powermenu module and SUPER+CTRL+q hotkey.

set -euo pipefail

rofi_menu() {
    local prompt="$1" lines="$2" height="$3"
    rofi -dmenu -i -no-show-icons -p "$prompt" \
        -hover-select -me-select-entry "" -me-accept-entry "!MousePrimary" \
        -config "$HOME/.config/rofi/config.rasi" \
        -theme-str "
            window { location: center; anchor: center; width: 240px; height: ${height}; border: 2px; border-color: #88C0D0; border-radius: 6px; padding: 8px; }
            mainbox { margin: 0; spacing: 6px; children: [ inputbar, listview ]; }
            inputbar { children: [ prompt ]; margin: 0 0 4px 0; padding: 0; border: 0; background-color: transparent; }
            prompt { font: \"MesloLGS Nerd Font Mono 12\"; margin: 0; padding: 4px 8px; }
            listview { lines: ${lines}; fixed-height: true; margin: 0; padding: 0; spacing: 2px; scrollbar: false; background-color: transparent; }
            element { padding: 8px 10px; cursor: pointer; }
            element-text { font: \"MesloLGS Nerd Font Mono 11\"; cursor: inherit; }
            element-icon { enabled: false; }
        "
}

confirm() {
    local choice
    sleep 0.1
    choice="$(printf 'Yes\nNo\n' | rofi_menu "$1" 2 145px)" || return 1
    [[ "$choice" == "Yes" ]]
}

lock_screen() {
    if pgrep -x xss-lock >/dev/null 2>&1; then
        loginctl lock-session "${XDG_SESSION_ID:-}"
    else
        # Delay slightly so rofi exits and releases its X11 grab before locking
        lock_cmd="$(command -v dwm-lock || echo "$HOME/.local/share/dwm-sky/scripts/dwm-lock")"
        (sleep 0.2; "$lock_cmd") >/dev/null 2>&1 &
    fi
}

options=$'󰌾  Lock\n󰒲  Suspend\n󰍃  Log out\n󰜉  Reboot\n󰐥  Shut down'
chosen="$(printf '%s\n' "$options" | rofi_menu "Power" 5 265px)" || exit 0

case "$chosen" in
    *"Lock")
        lock_screen
        ;;
    *"Suspend")
        systemctl suspend
        ;;
    *"Log out")
        confirm "Log out?" && pkill -TERM -x dwm
        ;;
    *"Reboot")
        confirm "Reboot?" && systemctl reboot
        ;;
    *"Shut down")
        confirm "Shut down?" && systemctl poweroff
        ;;
esac
