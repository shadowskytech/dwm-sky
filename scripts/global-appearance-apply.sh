#!/bin/bash
# Apply the GTK/Qt appearance part of the active DWM-Sky theme.
#
# Updates GTK4 dark preference cleanly (Adwaita/Adwaita-dark only, never
# forcing third-party GTK3 themes onto GTK4), GTK2/3 themes with dark_mode
# fallback, and Qt5/Qt6 Fusion color palettes in qt5ct/qt6ct.

set -euo pipefail

if command -v flock >/dev/null 2>&1; then
    exec 9>"${XDG_RUNTIME_DIR:-/tmp}/dwm-sky-appearance-${UID:-$(id -u)}.lock"
    flock 9
fi

THEMES_FILE="$HOME/.config/dwm-sky/themes.toml"
if [[ ! -f "$THEMES_FILE" ]]; then
    echo "global-appearance-apply: themes.toml not found at $THEMES_FILE" >&2
    exit 1
fi

toml_get() {
    local section="$1" key="$2" file="$3"
    awk -v sec="[$section]" -v key="$key" '
        /^\[/ { in_sec = ($0 == sec) }
        in_sec && $0 ~ "^[[:space:]]*" key "[[:space:]]*=" {
            sub(/^[^=]*=[[:space:]]*/, "")
            gsub(/"/, "")
            gsub(/[[:space:]]+#.*$/, "")
            sub(/[[:space:]]+$/, "")
            print
            exit
        }
    ' "$file"
}

THEME_NAME="$(toml_get active theme "$THEMES_FILE")"
if [[ -z "$THEME_NAME" ]]; then
    echo "global-appearance-apply: no active theme in $THEMES_FILE" >&2
    exit 1
fi

SECTION="theme.$THEME_NAME"
theme_get() {
    toml_get "$SECTION" "$1" "$THEMES_FILE"
}

DARK_MODE="$(theme_get dark_mode)"
GTK_THEME="$(theme_get gtk_theme)"
QT_COLOR_SCHEME="$(theme_get qt_color_scheme)"

theme_is_installed() {
    local name="$1"
    [[ -n "$name" ]] && { [[ -d "$HOME/.themes/$name" || -d "/usr/share/themes/$name" ]]; }
}

rewrite_ini_key() {
    local file="$1" section="$2" key="$3" value="$4" tmp
    [[ -f "$file" ]] || return 1
    tmp=$(mktemp "${file}.phase2.XXXXXX")
    if ! awk -v sec="$section" -v key="$key" -v value="$value" '
        BEGIN { in_sec = 0; found_sec = 0; changed = 0 }
        /^[[:space:]]*\[.*\][[:space:]]*$/ {
            if (in_sec && !changed) {
                print key "=" value
                changed = 1
            }
            in_sec = ($0 ~ "^[[:space:]]*\\[" sec "\\][[:space:]]*$")
            if (in_sec) found_sec = 1
            print
            next
        }
        in_sec && $0 ~ "^[[:space:]]*" key "[[:space:]]*=" {
            print key "=" value
            changed = 1
            next
        }
        { print }
        END {
            if (!found_sec) {
                print "[" sec "]"
                print key "=" value
            } else if (!changed) {
                print key "=" value
            }
        }
    ' "$file" > "$tmp"; then
        rm -f "$tmp"
        return 1
    fi
    # Redirecting into the existing path preserves symlinks.
    cat "$tmp" > "$file"
    rm -f "$tmp"
}

rewrite_gtkrc_theme() {
    local file="$1" value="$2" tmp
    [[ -f "$file" ]] || return 1
    tmp=$(mktemp "${file}.phase2.XXXXXX")
    if ! awk -v value="$value" '
        BEGIN { changed = 0 }
        /^[[:space:]]*gtk-theme-name[[:space:]]*=/ {
            print "gtk-theme-name=\"" value "\""
            changed = 1
            next
        }
        { print }
        END { if (!changed) print "gtk-theme-name=\"" value "\"" }
    ' "$file" > "$tmp"; then
        rm -f "$tmp"
        return 1
    fi
    cat "$tmp" > "$file"
    rm -f "$tmp"
}

write_qt_palette_file() {
    local dst="$1"
    local bg bg_alt fg fg_alt accent urgent dark
    bg="$(theme_get polybar_bg)"
    bg_alt="$(theme_get polybar_bg_alt)"
    fg="$(theme_get polybar_fg)"
    fg_alt="$(theme_get polybar_fg_alt)"
    accent="$(theme_get polybar_accent)"
    urgent="$(theme_get polybar_urgent)"
    dark="${DARK_MODE:-true}"
    [[ -n "$bg" && -n "$fg" ]] || return 1
    [[ -n "$bg_alt" ]] || bg_alt="$bg"
    [[ -n "$fg_alt" ]] || fg_alt="$fg"
    [[ -n "$accent" ]] || accent="$fg"
    [[ -n "$urgent" ]] || urgent="$accent"

    mkdir -p "$(dirname "$dst")"
    awk -v bg="$bg" -v bg_alt="$bg_alt" -v fg="$fg" -v fg_alt="$fg_alt" \
        -v accent="$accent" -v urgent="$urgent" -v dark="$dark" '
        function h2d(s,   i, c, v) {
            s = tolower(s)
            gsub(/^#/, "", s)
            v = 0
            for (i = 1; i <= length(s); i++) {
                c = index("0123456789abcdef", substr(s, i, 1)) - 1
                v = v * 16 + (c < 0 ? 0 : c)
            }
            return v
        }
        function clamp(x) { return x < 0 ? 0 : (x > 255 ? 255 : int(x + 0.5)) }
        function mix(a, b, t,   ra, ga, ba, rb, gb, bb) {
            ra = h2d(substr(a, 2, 2)); ga = h2d(substr(a, 4, 2)); ba = h2d(substr(a, 6, 2))
            rb = h2d(substr(b, 2, 2)); gb = h2d(substr(b, 4, 2)); bb = h2d(substr(b, 6, 2))
            return sprintf("#ff%02x%02x%02x",
                clamp(ra + (rb - ra) * t),
                clamp(ga + (gb - ga) * t),
                clamp(ba + (bb - ba) * t))
        }
        function luma(c) {
            return (0.299 * h2d(substr(c, 2, 2)) + 0.587 * h2d(substr(c, 4, 2)) + 0.114 * h2d(substr(c, 6, 2)))
        }
        function ff(c) { gsub(/^#/, "", c); return "#ff" tolower(c) }
        function alpha80(c) { gsub(/^#/, "", c); return "#80" tolower(c) }
        BEGIN {
            if (dark == "false") {
                base = mix(bg, "#ffffff", 0.70)
                bright = "#ff050505"
                light_col = mix(bg_alt, "#ffffff", 0.35)
                midlight = mix(bg_alt, "#ffffff", 0.18)
                dark_col = mix(bg_alt, "#000000", 0.25)
                mid_col = mix(bg_alt, "#000000", 0.12)
                shadow = mix(bg, "#000000", 0.35)
            } else {
                base = mix(bg, bg_alt, 0.25)
                bright = "#ffffffff"
                light_col = mix(bg_alt, fg, 0.28)
                midlight = mix(bg_alt, fg, 0.14)
                dark_col = mix(bg, "#000000", 0.35)
                mid_col = mix(bg_alt, fg, 0.08)
                shadow = mix(bg, "#000000", 0.55)
            }
            hi_txt = (luma(accent) > 145) ? "#ff111111" : "#fff9f9f9"
            fg_ff = ff(fg); bg_ff = ff(bg); bga_ff = ff(bg_alt)
            fga_ff = ff(fg_alt); acc_ff = ff(accent); urg_ff = ff(urgent)
            acc_inact = mix(accent, bg, 0.25)
            ph = alpha80(fg)

            print "[ColorScheme]"
            printf "active_colors=%s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s\n",
                fg_ff, bga_ff, light_col, midlight, dark_col, mid_col, fg_ff, bright, fg_ff, base, bg_ff, shadow, acc_ff, hi_txt, acc_ff, urg_ff, bg_ff, fg_ff, bga_ff, fg_ff, ph
            printf "disabled_colors=%s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s\n",
                fga_ff, bga_ff, light_col, midlight, dark_col, mid_col, fga_ff, bright, fga_ff, base, bg_ff, shadow, acc_inact, fga_ff, acc_ff, urg_ff, bg_ff, fga_ff, bga_ff, fg_ff, ph
            printf "inactive_colors=%s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s\n",
                fg_ff, bga_ff, light_col, midlight, dark_col, mid_col, fg_ff, bright, fg_ff, base, bg_ff, shadow, acc_inact, fg_ff, acc_ff, urg_ff, bg_ff, fg_ff, bga_ff, fg_ff, ph
        }
    ' > "$dst"
}

if [[ "$DARK_MODE" == "false" ]]; then
    GTK_DARK=0
    GTK_COLOR_SCHEME=prefer-light
    GTK4_THEME="Adwaita"
    FALLBACK_GTK="Adwaita"
else
    GTK_DARK=1
    GTK_COLOR_SCHEME=prefer-dark
    GTK4_THEME="Adwaita-dark"
    FALLBACK_GTK="Adwaita-dark"
fi

# Keep GTK4 free of third-party gtk3 themes (e.g. Nordic) that distort CSD edges on X11.
for gtk_settings in \
    "$HOME/.config/gtk-3.0/settings.ini" \
    "$HOME/.config/gtk-4.0/settings.ini"; do
    rewrite_ini_key "$gtk_settings" Settings gtk-application-prefer-dark-theme "$GTK_DARK" || true
done
if theme_is_installed "$GTK4_THEME"; then
    rewrite_ini_key "$HOME/.config/gtk-4.0/settings.ini" Settings gtk-theme-name "$GTK4_THEME" || true
fi

if command -v gsettings >/dev/null 2>&1; then
    if gsettings writable org.gnome.desktop.interface color-scheme >/dev/null 2>&1; then
        gsettings set org.gnome.desktop.interface color-scheme "$GTK_COLOR_SCHEME" \
            || printf 'GSettings color-scheme update failed\n' >&2
    fi
fi

TARGET_GTK_THEME=""
if theme_is_installed "$GTK_THEME"; then
    TARGET_GTK_THEME="$GTK_THEME"
elif theme_is_installed "$FALLBACK_GTK"; then
    TARGET_GTK_THEME="$FALLBACK_GTK"
fi

if [[ -n "$TARGET_GTK_THEME" ]]; then
    rewrite_ini_key "$HOME/.config/gtk-3.0/settings.ini" Settings gtk-theme-name "$TARGET_GTK_THEME" || true
    rewrite_gtkrc_theme "$HOME/.gtkrc-2.0" "$TARGET_GTK_THEME" || true
    if command -v gsettings >/dev/null 2>&1 && \
       gsettings writable org.gnome.desktop.interface gtk-theme >/dev/null 2>&1; then
        gsettings set org.gnome.desktop.interface gtk-theme "$TARGET_GTK_THEME" \
            || printf 'GSettings GTK theme update failed\n' >&2
    fi
    printf 'GTK2/3 theme updated: %s\n' "$TARGET_GTK_THEME"
fi

for qt_app in qt5ct qt6ct; do
    qt_conf="$HOME/.config/$qt_app/$qt_app.conf"
    [[ -f "$qt_conf" ]] || continue
    qt_scheme=""
    if [[ -n "$QT_COLOR_SCHEME" && -f "/usr/share/$qt_app/colors/$QT_COLOR_SCHEME.conf" ]]; then
        qt_scheme="/usr/share/$qt_app/colors/$QT_COLOR_SCHEME.conf"
    else
        qt_scheme="$HOME/.config/$qt_app/colors/dwm-sky.conf"
        write_qt_palette_file "$qt_scheme" || qt_scheme=""
    fi
    if [[ -n "$qt_scheme" ]]; then
        rewrite_ini_key "$qt_conf" Appearance color_scheme_path "$qt_scheme" || true
        rewrite_ini_key "$qt_conf" Appearance custom_palette true || true
        printf '%s color scheme updated: %s\n' "$qt_app" "$qt_scheme"
    fi
done

printf 'global-appearance-apply: processed theme %s\n' "$THEME_NAME"
