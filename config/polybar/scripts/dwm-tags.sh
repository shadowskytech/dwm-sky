#!/usr/bin/env bash
# dwm-tags.sh — Event-driven clickable EWMH workspace indicator for Polybar.

BAR_BG="${DWM_TAG_BAR_BG:-#2e3440}"
COLOR_ACTIVE="${DWM_TAG_ACTIVE_COLOR:-#81a1c1}"
COLOR_ACTIVE_BG="${DWM_TAG_ACTIVE_BG:-#3b4252}"
COLOR_OCCUPIED="${DWM_TAG_OCCUPIED_COLOR:-#d8dee9}"
COLOR_URGENT="${DWM_TAG_URGENT_COLOR:-#bf616a}"

FONT_ACTIVE="${DWM_TAG_ACTIVE_FONT:-3}"
FONT_OCCUPIED="${DWM_TAG_OCCUPIED_FONT:-2}"
FONT_URGENT="${DWM_TAG_URGENT_FONT:-3}"

update_tags() {
    local -A occupied_tags=()
    local -A urgent_tags=()
    local client_list win_id desktop hints current output="" tag i

    client_list="$(xprop -root _NET_CLIENT_LIST 2>/dev/null | cut -d'#' -f2)"
    if [ -n "$client_list" ]; then
        for win_id in ${client_list//,/ }; do
            [ -n "$win_id" ] || continue
            desktop="$(xprop -id "$win_id" _NET_WM_DESKTOP 2>/dev/null | awk '{print $3}')"
            if [[ "$desktop" =~ ^[0-8]$ ]]; then
                occupied_tags["$desktop"]=1
                hints="$(xprop -id "$win_id" WM_HINTS 2>/dev/null)"
                if [[ "$hints" == *"urgency hint"* ]]; then
                    urgent_tags["$desktop"]=1
                fi
            fi
        done
    fi

    current="$(xprop -root _NET_CURRENT_DESKTOP 2>/dev/null | awk '{print $3}')"
    [[ "$current" =~ ^[0-8]$ ]] || current=0

    for i in {0..8}; do
        tag=$((i + 1))
        if [ "$i" = "$current" ]; then
            # Inset pill: bar-bg top/bottom masks (line-size = 4) around bg-alt
            output+="%{A1:dwm-view $i:}%{o${BAR_BG}}%{+o}%{u${BAR_BG}}%{+u}%{B${COLOR_ACTIVE_BG}}%{F${COLOR_ACTIVE}}%{T${FONT_ACTIVE}} $tag %{T-}%{F-}%{B-}%{-u}%{-o}%{A} "
        elif [ "${urgent_tags[$i]:-0}" = "1" ]; then
            output+="%{A1:dwm-view $i:}%{F${COLOR_URGENT}}%{T${FONT_URGENT}} $tag %{T-}%{F-}%{A} "
        elif [ "${occupied_tags[$i]:-0}" = "1" ]; then
            output+="%{A1:dwm-view $i:}%{F${COLOR_OCCUPIED}}%{T${FONT_OCCUPIED}} $tag %{T-}%{F-}%{A} "
        fi
    done

    printf '%s\n' "${output:- }"
}

if [ "${1:-}" = "--tail" ]; then
    update_tags
    xprop -root -spy DWM_TAG_UPDATE _NET_CURRENT_DESKTOP _NET_CLIENT_LIST 2>/dev/null |
    while IFS= read -r _; do
        update_tags
    done
else
    update_tags
fi
