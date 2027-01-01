#!/bin/bash
set -euo pipefail

REPO_DIR="$(CDPATH='' cd "$(dirname "$0")/.." && pwd)"
TMP_HOME="$(mktemp -d)"
trap 'rm -rf "$TMP_HOME"' EXIT

export HOME="$TMP_HOME"
export XDG_CONFIG_HOME="$TMP_HOME/.config"
export XDG_DATA_HOME="$TMP_HOME/.local/share"
export XDG_RUNTIME_DIR="$TMP_HOME/run"
mkdir -p "$XDG_RUNTIME_DIR" \
    "$XDG_CONFIG_HOME/dwm-sky" \
    "$XDG_CONFIG_HOME/gtk-3.0" \
    "$XDG_CONFIG_HOME/gtk-4.0" \
    "$XDG_CONFIG_HOME/xsettingsd" \
    "$XDG_CONFIG_HOME/qt5ct" \
    "$XDG_CONFIG_HOME/qt6ct" \
    "$XDG_CONFIG_HOME/alacritty" \
    "$XDG_CONFIG_HOME/copyq" \
    "$XDG_CONFIG_HOME/dunst" \
    "$XDG_CONFIG_HOME/rofi/themes"

cp "$REPO_DIR/config/themes.toml" "$XDG_CONFIG_HOME/dwm-sky/themes.toml"
cp "$REPO_DIR/config/xsettingsd/xsettingsd.conf" "$XDG_CONFIG_HOME/xsettingsd/xsettingsd.conf"

cat > "$XDG_CONFIG_HOME/gtk-3.0/settings.ini" <<'EOF'
[Settings]
gtk-theme-name=Nordic
gtk-cursor-theme-name=TestCursor
gtk-cursor-theme-size=32
gtk-application-prefer-dark-theme=1
EOF
cat > "$XDG_CONFIG_HOME/gtk-4.0/settings.ini" <<'EOF'
[Settings]
gtk-theme-name=Nordic
gtk-application-prefer-dark-theme=1
EOF
printf 'gtk-theme-name="Nordic"\n' > "$HOME/.gtkrc-2.0"
printf '/* user custom rule */\n' > "$XDG_CONFIG_HOME/gtk-3.0/gtk.css"
cat > "$XDG_CONFIG_HOME/copyq/copyq.conf" <<'EOF'
[Theme]
bg=#000000
fg=#ffffff
EOF
printf '[KDE]\nShowDeleteCommand=false\n' > "$XDG_CONFIG_HOME/kdeglobals"
if [[ -e /usr/share/themes/Nordic/gtk-4.0/gtk.css ]]; then
    ln -sfn /usr/share/themes/Nordic/gtk-4.0/gtk.css "$XDG_CONFIG_HOME/gtk-4.0/gtk.css"
    ln -sfn /usr/share/themes/Nordic/gtk-4.0/gtk-dark.css "$XDG_CONFIG_HOME/gtk-4.0/gtk-dark.css"
fi

cat > "$XDG_CONFIG_HOME/qt5ct/qt5ct.conf" <<'EOF'
[Appearance]
custom_palette=false
style=Fusion
EOF
cat > "$XDG_CONFIG_HOME/qt6ct/qt6ct.conf" <<'EOF'
[Appearance]
custom_palette=false
style=kvantum
EOF

# 1. Verify the curated Nord preset emits color-only tokens, proper theme fallback, and passes check-theme.py
sed -i 's/^theme = .*/theme = "nord"/' "$XDG_CONFIG_HOME/dwm-sky/themes.toml"
bash "$REPO_DIR/scripts/global-appearance-apply.sh" >/dev/null
[[ -s "$XDG_CONFIG_HOME/gtk-3.0/dwm-sky.css" ]]
[[ -s "$XDG_CONFIG_HOME/gtk-4.0/dwm-sky.css" ]]
[[ -s "$XDG_CONFIG_HOME/qt5ct/colors/dwm-sky.conf" ]]
[[ -s "$XDG_CONFIG_HOME/qt6ct/colors/dwm-sky.conf" ]]
grep -qF "theme: nord" "$XDG_CONFIG_HOME/gtk-4.0/dwm-sky.css"
grep -qF "@define-color accent_fg_color #111111;" "$XDG_CONFIG_HOME/gtk-3.0/dwm-sky.css"
grep -qF -- "--view-bg-color:" "$XDG_CONFIG_HOME/gtk-4.0/dwm-sky.css"
! grep -qF "treeview.view header button" "$XDG_CONFIG_HOME/gtk-3.0/dwm-sky.css"
! grep -qF "scale > trough > highlight" "$XDG_CONFIG_HOME/gtk-4.0/dwm-sky.css"

expected_gtk3_dark="Adwaita-dark"
[[ -d /usr/share/themes/adw-gtk3-dark || -d "$HOME/.local/share/themes/adw-gtk3-dark" ]] && expected_gtk3_dark="adw-gtk3-dark"

grep -qF '@import "dwm-sky.css";' "$XDG_CONFIG_HOME/gtk-3.0/gtk.css"
grep -qF '@import "dwm-sky.css";' "$XDG_CONFIG_HOME/gtk-4.0/gtk.css"
grep -qF "Net/ThemeName \"$expected_gtk3_dark\"" "$XDG_CONFIG_HOME/xsettingsd/xsettingsd.conf"
grep -q "^gtk-theme-name=$expected_gtk3_dark$" "$XDG_CONFIG_HOME/gtk-3.0/settings.ini"
grep -q '^gtk-application-prefer-dark-theme=1$' "$XDG_CONFIG_HOME/gtk-3.0/settings.ini"
grep -q '^gtk-interface-color-scheme=dark$' "$XDG_CONFIG_HOME/gtk-4.0/settings.ini"
! grep -q '^gtk-theme-name=' "$XDG_CONFIG_HOME/gtk-4.0/settings.ini"
grep -q '^gtk-theme-name="Adwaita-dark"$' "$HOME/.gtkrc-2.0"
grep -q '^custom_palette=true$' "$XDG_CONFIG_HOME/qt5ct/qt5ct.conf"
grep -q '^custom_palette=false$' "$XDG_CONFIG_HOME/qt6ct/qt6ct.conf"
grep -qF 'BackgroundNormal=46,52,64' "$XDG_CONFIG_HOME/kdeglobals"
grep -qF 'ColorScheme=DwmSky' "$XDG_CONFIG_HOME/kdeglobals"
grep -qF 'ShowDeleteCommand=false' "$XDG_CONFIG_HOME/kdeglobals"
grep -qF 'BackgroundNormal=46,52,64' "$XDG_DATA_HOME/color-schemes/DwmSky.colors"
grep -qF 'Name=DwmSky' "$XDG_DATA_HOME/color-schemes/DwmSky.colors"
grep -qF 'bg=#2e3440' "$XDG_CONFIG_HOME/copyq/copyq.conf"
python3 - "$XDG_CONFIG_HOME/kdeglobals" <<'PY'
import configparser, sys
cp = configparser.ConfigParser(interpolation=None)
cp.optionxform = str
cp.read(sys.argv[1])
assert cp.get("UiSettings", "ColorScheme") == "DwmSky"
assert cp.get("General", "ColorScheme") == "DwmSky"
PY

python3 "$REPO_DIR/scripts/check-theme.py"

# 2. Verify light custom theme clears custom GTK CSS and uses adw-gtk3 / Adwaita fallback
expected_gtk3_light="Adwaita"
[[ -d /usr/share/themes/adw-gtk3 || -d "$HOME/.local/share/themes/adw-gtk3" ]] && expected_gtk3_light="adw-gtk3"

cat >> "$XDG_CONFIG_HOME/dwm-sky/themes.toml" <<'EOF'

[theme.testlight]
dark_mode = false
polybar_bg = "#fafafa"
polybar_bg_alt = "#eeeeee"
polybar_fg = "#111111"
polybar_fg_alt = "#666666"
polybar_accent = "#2266aa"
polybar_urgent = "#cc2222"
EOF
sed -i 's/^theme = .*/theme = "testlight"/' "$XDG_CONFIG_HOME/dwm-sky/themes.toml"
bash "$REPO_DIR/scripts/global-appearance-apply.sh" >/dev/null
[[ ! -s "$XDG_CONFIG_HOME/gtk-3.0/gtk.css" ]]
[[ ! -s "$XDG_CONFIG_HOME/gtk-4.0/gtk.css" ]]
grep -qF "Net/ThemeName \"$expected_gtk3_light\"" "$XDG_CONFIG_HOME/xsettingsd/xsettingsd.conf"
grep -q "^gtk-theme-name=$expected_gtk3_light$" "$XDG_CONFIG_HOME/gtk-3.0/settings.ini"
grep -q '^gtk-application-prefer-dark-theme=0$' "$XDG_CONFIG_HOME/gtk-3.0/settings.ini"
grep -q '^gtk-interface-color-scheme=light$' "$XDG_CONFIG_HOME/gtk-4.0/settings.ini"
grep -q '^gtk-theme-name="Adwaita"$' "$HOME/.gtkrc-2.0"
grep -qF '#fffafafa' "$XDG_CONFIG_HOME/qt5ct/colors/dwm-sky.conf"

# 3. Verify theme-apply.sh --no-restart syncs appearance + reads cursor from settings.ini and rejects bad cursor size cleanly
sed -i 's/^theme = .*/theme = "nord"/' "$XDG_CONFIG_HOME/dwm-sky/themes.toml"
bash "$REPO_DIR/scripts/theme-apply.sh" --no-restart >/dev/null
grep -q '^gtk-application-prefer-dark-theme=1$' "$XDG_CONFIG_HOME/gtk-3.0/settings.ini"
grep -qF 'theme: nord' "$XDG_CONFIG_HOME/gtk-3.0/dwm-sky.css"
grep -qF 'export XCURSOR_THEME="TestCursor"' "$XDG_CONFIG_HOME/dwm-sky/theme-env.sh"
grep -qF 'export XCURSOR_SIZE="32"' "$XDG_CONFIG_HOME/dwm-sky/theme-env.sh"
grep -qF "background = '#2E3440'" "$XDG_CONFIG_HOME/alacritty/active-theme.toml"
grep -qF 'bg               = #2e3440' "$XDG_CONFIG_HOME/polybar/themes/minimal/colors.ini"

sed -i 's/^gtk-cursor-theme-size=.*/gtk-cursor-theme-size=24 px/' "$XDG_CONFIG_HOME/gtk-3.0/settings.ini"
bash "$REPO_DIR/scripts/theme-apply.sh" --no-restart >/dev/null
bash -n "$XDG_CONFIG_HOME/dwm-sky/theme-env.sh"
grep -qF 'export XCURSOR_SIZE="24"' "$XDG_CONFIG_HOME/dwm-sky/theme-env.sh"

# 4. Verify bad hex color aborts even with leaked env vars and preserves previous files
PREV_GTK_HASH=$(sha256sum "$XDG_CONFIG_HOME/gtk-4.0/dwm-sky.css" | awk '{print $1}')
PREV_PB_HASH=$(sha256sum "$XDG_CONFIG_HOME/polybar/themes/minimal/colors.ini" | awk '{print $1}')
cat >> "$XDG_CONFIG_HOME/dwm-sky/themes.toml" <<'EOF'

[theme.broken]
polybar_bg = "not-hex"
polybar_fg = "#ffffff"
EOF
sed -i 's/^theme = .*/theme = "broken"/' "$XDG_CONFIG_HOME/dwm-sky/themes.toml"
if THEME_NAME=nord BG=#000000 bash "$REPO_DIR/scripts/global-appearance-apply.sh" >/dev/null 2>&1; then
    echo "FAIL: expected invalid hex color to fail in global-appearance-apply.sh" >&2
    exit 1
fi
if THEME_NAME=nord PB_BG=#000000 bash "$REPO_DIR/scripts/theme-apply.sh" --no-restart >/dev/null 2>&1; then
    echo "FAIL: expected invalid hex color to fail in theme-apply.sh" >&2
    exit 1
fi
[[ "$PREV_GTK_HASH" == "$(sha256sum "$XDG_CONFIG_HOME/gtk-4.0/dwm-sky.css" | awk '{print $1}')" ]]
[[ "$PREV_PB_HASH" == "$(sha256sum "$XDG_CONFIG_HOME/polybar/themes/minimal/colors.ini" | awk '{print $1}')" ]]

echo "All theme apply tests passed."
