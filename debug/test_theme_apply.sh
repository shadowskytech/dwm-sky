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

# 1. Verify the curated Nord preset succeeds and preserves user CSS + kvantum choice
sed -i 's/^theme = .*/theme = "nord"/' "$XDG_CONFIG_HOME/dwm-sky/themes.toml"
bash "$REPO_DIR/scripts/global-appearance-apply.sh" >/dev/null
[[ -s "$XDG_CONFIG_HOME/gtk-3.0/dwm-sky.css" ]]
[[ -s "$XDG_CONFIG_HOME/gtk-4.0/dwm-sky.css" ]]
[[ -s "$XDG_CONFIG_HOME/qt5ct/colors/dwm-sky.conf" ]]
[[ -s "$XDG_CONFIG_HOME/qt6ct/colors/dwm-sky.conf" ]]
grep -qF "theme: nord" "$XDG_CONFIG_HOME/gtk-4.0/dwm-sky.css"
grep -qF "treeview.view header button" "$XDG_CONFIG_HOME/gtk-3.0/dwm-sky.css"
grep -qF "scale > trough > highlight" "$XDG_CONFIG_HOME/gtk-4.0/dwm-sky.css"

grep -qF '@import "dwm-sky.css";' "$XDG_CONFIG_HOME/gtk-3.0/gtk.css"
grep -qF '/* user custom rule */' "$XDG_CONFIG_HOME/gtk-3.0/gtk.css"
grep -qF 'Net/ThemeName "Adwaita"' "$XDG_CONFIG_HOME/xsettingsd/xsettingsd.conf"
grep -q '^gtk-theme-name=Adwaita$' "$XDG_CONFIG_HOME/gtk-3.0/settings.ini"
grep -q '^gtk-application-prefer-dark-theme=1$' "$XDG_CONFIG_HOME/gtk-3.0/settings.ini"
! grep -q '^gtk-theme-name=' "$XDG_CONFIG_HOME/gtk-4.0/settings.ini"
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

if python3 -c 'import gi' 2>/dev/null; then
python3 - "$XDG_CONFIG_HOME" <<'PY'
import os, sys, gi
cfg = sys.argv[1]
gi.require_version("Gtk", "3.0")
from gi.repository import Gtk as Gtk3
p3 = Gtk3.CssProvider()
p3.connect("parsing-error", lambda _p, _s, err: sys.exit(f"GTK3 CSS error: {err}"))
p3.load_from_path(os.path.join(cfg, "gtk-3.0/gtk.css"))
if os.environ.get("DISPLAY"):
    Gtk3.init([])
    w = Gtk3.Window()
    Gtk3.StyleContext.add_provider_for_screen(w.get_screen(), p3, Gtk3.STYLE_PROVIDER_PRIORITY_USER)
    box = Gtk3.Box(orientation=Gtk3.Orientation.VERTICAL)
    w.add(box)
    btn = Gtk3.Button(label="Normal")
    btn_flat = Gtk3.Button(label="Flat"); btn_flat.get_style_context().add_class("flat")
    entry = Gtk3.Entry()
    entry_dis = Gtk3.Entry(); entry_dis.set_sensitive(False)
    ib = Gtk3.InfoBar(); ib.set_message_type(Gtk3.MessageType.INFO)
    sb = Gtk3.Statusbar()
    for wid in (btn, btn_flat, entry, entry_dis, ib, sb):
        box.add(wid)
    w.show_all()

    def hex_bg(wid):
        ctx = wid.get_style_context()
        r = ctx.get_background_color(ctx.get_state())
        return "#{:02x}{:02x}{:02x}".format(round(r.red * 255), round(r.green * 255), round(r.blue * 255))

    def hex_fg(wid):
        ctx = wid.get_style_context()
        r = ctx.get_color(ctx.get_state())
        return "#{:02x}{:02x}{:02x}".format(round(r.red * 255), round(r.green * 255), round(r.blue * 255))

    assert hex_bg(w) == "#2e3440", f"expected window #2e3440, got {hex_bg(w)}"
    assert hex_bg(btn) == "#3b4252", f"expected button #3b4252, got {hex_bg(btn)}"
    assert hex_fg(btn) == "#d8dee9", f"expected button fg #d8dee9, got {hex_fg(btn)}"
    assert btn_flat.get_style_context().get_background_color(btn_flat.get_style_context().get_state()).alpha == 0.0
    assert hex_fg(entry_dis) != hex_fg(entry), "disabled entry fg should differ from enabled entry"
    ib_box = ib.get_children()[0].get_children()[0]
    assert hex_bg(ib_box) == "#3b4252", f"expected infobar #3b4252, got {hex_bg(ib_box)}"
    w.destroy()
PY
python3 - "$XDG_CONFIG_HOME" <<'PY'
import os, sys, gi
cfg = sys.argv[1]
gi.require_version("Gtk", "4.0")
from gi.repository import Gtk as Gtk4
p4 = Gtk4.CssProvider()
p4.connect("parsing-error", lambda _p, _s, err: sys.exit(f"GTK4 CSS error: {err}"))
p4.load_from_path(os.path.join(cfg, "gtk-4.0/gtk.css"))
PY
fi

# 2. Verify light custom theme switches to Adwaita + custom Qt palette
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
grep -qF 'Net/ThemeName "Adwaita"' "$XDG_CONFIG_HOME/xsettingsd/xsettingsd.conf"
grep -qF 'gtk-theme-name=Adwaita' "$XDG_CONFIG_HOME/gtk-3.0/settings.ini"
grep -qF 'gtk-application-prefer-dark-theme=0' "$XDG_CONFIG_HOME/gtk-3.0/settings.ini"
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
