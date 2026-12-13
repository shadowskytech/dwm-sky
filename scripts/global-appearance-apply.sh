#!/bin/bash
# Apply the GTK/Qt appearance part of the active DWM-Sky theme.
#
# Reads ~/.config/dwm-sky/themes.toml, validates hex colors, generates isolated
# GTK3/GTK4 color stylesheets (dwm-sky.css) on top of Adwaita/Adwaita-dark,
# updates xsettingsd, and writes Qt5/Qt6 palettes in qt5ct/qt6ct.

set -euo pipefail

if command -v flock >/dev/null 2>&1; then
    exec 9>"${XDG_RUNTIME_DIR:-/tmp}/dwm-sky-appearance-${UID:-$(id -u)}.lock"
    flock 9
fi

THEMES_FILE="${XDG_CONFIG_HOME:-$HOME/.config}/dwm-sky/themes.toml"
if [[ ! -f "$THEMES_FILE" ]]; then
    echo "global-appearance-apply: themes.toml not found at $THEMES_FILE" >&2
    exit 1
fi

command -v python3 >/dev/null 2>&1 || {
    echo "global-appearance-apply: python3 is required" >&2
    exit 1
}

# Parse and validate active theme + colors once via stdlib tomllib before any writes.
_theme_vars="$(
python3 - "$THEMES_FILE" <<'PY'
import re, shlex, sys, tomllib

with open(sys.argv[1], "rb") as f:
    data = tomllib.load(f)

name = data.get("active", {}).get("theme", "")
if not isinstance(name, str) or not name:
    sys.exit("global-appearance-apply: no [active] theme in themes.toml")

sec = data.get("theme", {}).get(name)
if not isinstance(sec, dict):
    sys.exit(f"global-appearance-apply: missing [theme.{name}] in themes.toml")

def pick(*keys, default=None):
    for k in keys:
        v = sec.get(k)
        if isinstance(v, str) and v.strip():
            return v.strip()
    return default

bg = pick("bg", "polybar_bg", "term_bg", "normbgcolor")
surface = pick("surface", "polybar_bg_alt", "normbgcolor", default=bg)
fg = pick("fg", "polybar_fg", "term_fg", "selfgcolor")
muted = pick("muted", "polybar_fg_alt", "term_color8", default=fg)
accent = pick("accent", "polybar_accent", "selbordercolor", default=fg)
urgent = pick("urgent", "error", "polybar_urgent", "term_color1", default=accent)
success = pick("success", "term_color2", default="#a3be8c")
warning = pick("warning", "term_color3", default="#ebcb8b")
border = pick("border", "normbordercolor", default=surface)

if not bg or not fg:
    sys.exit(f"global-appearance-apply: [theme.{name}] missing base bg/fg colors")

hex_re = re.compile(r"^#[0-9a-fA-F]{6}$")
tokens = {
    "BG": bg,
    "SURFACE": surface,
    "FG": fg,
    "MUTED": muted,
    "ACCENT": accent,
    "URGENT": urgent,
    "SUCCESS": success,
    "WARNING": warning,
    "BORDER": border,
}
for k, v in tokens.items():
    if not hex_re.match(v):
        sys.exit(f"global-appearance-apply: invalid hex color for {k} in [theme.{name}]: {v}")

r, g, b = int(accent[1:3], 16), int(accent[3:5], 16), int(accent[5:7], 16)
luma = 0.299 * r + 0.587 * g + 0.114 * b
tokens["ACCENT_FG"] = "#111111" if luma > 180 else "#ffffff"

def mix_hex(a, b, t):
    return "#" + "".join(f"{round(int(a[i:i+2], 16) * (1 - t) + int(b[i:i+2], 16) * t):02x}" for i in (1, 3, 5))

tokens["DIM_FG"] = mix_hex(fg, bg, 0.45)
tokens["BTN_HOVER"] = mix_hex(surface, fg, 0.10)

def to_rgb(h):
    return f"{int(h[1:3], 16)},{int(h[3:5], 16)},{int(h[5:7], 16)}"

dark_raw = sec.get("dark_mode", True)
if isinstance(dark_raw, bool):
    dark_mode = "true" if dark_raw else "false"
else:
    dark_mode = "false" if str(dark_raw).lower() == "false" else "true"

out = {
    "THEME_NAME": name,
    "DARK_MODE": dark_mode,
    "QT_COLOR_SCHEME": pick("qt_color_scheme", default="") or "",
    **tokens,
    **{f"{k}_RGB": to_rgb(v) for k, v in tokens.items()},
}
for k, v in out.items():
    print(f"{k}={shlex.quote(v)}")
PY
)"
eval "$_theme_vars"

# Write content safely into target dir first, then copy in-place to preserve symlinks.
write_managed_file() {
    local dst="$1" tmp
    mkdir -p "$(dirname "$dst")"
    tmp=$(mktemp "${dst}.tmp.XXXXXX")
    cat > "$tmp"
    if [[ ! -s "$tmp" ]]; then
        rm -f "$tmp"
        return 1
    fi
    cat "$tmp" > "$dst"
    rm -f "$tmp"
}

rewrite_ini_key() {
    local file="$1" section="$2" key="$3" value="$4" tmp
    [[ -f "$file" ]] || return 1
    tmp=$(mktemp "${file}.tmp.XXXXXX")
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
    cat "$tmp" > "$file"
    rm -f "$tmp"
}

rewrite_flat_key() {
    local file="$1" pattern="$2" line="$3" tmp
    [[ -f "$file" ]] || return 1
    tmp=$(mktemp "${file}.tmp.XXXXXX")
    if ! awk -v pat="$pattern" -v line="$line" '
        BEGIN { changed = 0 }
        $0 ~ pat {
            print line
            changed = 1
            next
        }
        { print }
        END { if (!changed) print line }
    ' "$file" > "$tmp"; then
        rm -f "$tmp"
        return 1
    fi
    cat "$tmp" > "$file"
    rm -f "$tmp"
}

# Ensure user gtk.css imports generated dwm-sky.css without clobbering user rules.
ensure_gtk_css_import() {
    local gtk_css="$1" gtk_dir dark_css tmp
    gtk_dir="$(dirname "$gtk_css")"
    dark_css="$gtk_dir/gtk-dark.css"
    mkdir -p "$gtk_dir"
    # Unlink read-only system theme symlinks (e.g. from nwg-look -> /usr/share/themes/*).
    if [[ -L "$dark_css" ]] && [[ "$(readlink -f "$dark_css" 2>/dev/null || true)" == /usr/share/themes/* ]]; then
        rm -f "$dark_css"
    fi
    if [[ -L "$gtk_css" ]] && [[ "$(readlink -f "$gtk_css" 2>/dev/null || true)" == /usr/share/themes/* ]]; then
        rm -f "$gtk_css"
    fi
    if [[ ! -f "$gtk_css" ]]; then
        printf '@import "dwm-sky.css";\n' | write_managed_file "$gtk_css"
        return 0
    fi
    if grep -qF '@import "dwm-sky.css";' "$gtk_css"; then
        return 0
    fi
    tmp=$(mktemp "${gtk_css}.tmp.XXXXXX")
    {
        printf '@import "dwm-sky.css";\n\n'
        cat "$gtk_css"
    } > "$tmp"
    cat "$tmp" > "$gtk_css"
    rm -f "$tmp"
}

# Hand-tuned 21-role QPalette schemes for the curated themes (matching real
# accents with crisp contrast instead of generic math washes).
write_qt_palette_file() {
    local dst="$1"
    case "$THEME_NAME" in
        nord)
            write_managed_file "$dst" <<'EOF'
[ColorScheme]
active_colors=#ffd8dee9, #ff3b4252, #ff4c566a, #ff434c5e, #ff1e222a, #ff343a48, #ffd8dee9, #ffeceff4, #ffd8dee9, #ff343a48, #ff2e3440, #ff12151a, #ff5e81ac, #ffeceff4, #ff88c0d0, #ffbf616a, #ff2e3440, #ffd8dee9, #ff3b4252, #ffd8dee9, #80d8dee9
disabled_colors=#ff4c566a, #ff3b4252, #ff4c566a, #ff434c5e, #ff1e222a, #ff343a48, #ff4c566a, #ffeceff4, #ff4c566a, #ff343a48, #ff2e3440, #ff12151a, #ff4c566a, #ff4c566a, #ff88c0d0, #ffbf616a, #ff2e3440, #ffd8dee9, #ff3b4252, #ffd8dee9, #80d8dee9
inactive_colors=#ffd8dee9, #ff3b4252, #ff4c566a, #ff434c5e, #ff1e222a, #ff343a48, #ffd8dee9, #ffeceff4, #ffd8dee9, #ff343a48, #ff2e3440, #ff12151a, #ff4c566a, #ffd8dee9, #ff88c0d0, #ffbf616a, #ff2e3440, #ffd8dee9, #ff3b4252, #ffd8dee9, #80d8dee9
EOF
            return 0
            ;;
    esac

    local ff_fg="#ff${FG#\#}" ff_bg="#ff${BG#\#}" ff_surf="#ff${SURFACE#\#}"
    local ff_muted="#ff${MUTED#\#}" ff_acc="#ff${ACCENT#\#}" ff_urg="#ff${URGENT#\#}"
    local ff_hi="#ff${ACCENT_FG#\#}" ph="#80${FG#\#}"
    local bright="#ffffffff"
    [[ "$DARK_MODE" == "false" ]] && bright="#ff050505"

    write_managed_file "$dst" <<EOF
[ColorScheme]
active_colors=$ff_fg, $ff_surf, $ff_muted, $ff_surf, $ff_bg, $ff_surf, $ff_fg, $bright, $ff_fg, $ff_bg, $ff_bg, $ff_bg, $ff_acc, $ff_hi, $ff_acc, $ff_urg, $ff_bg, $ff_fg, $ff_surf, $ff_fg, $ph
disabled_colors=$ff_muted, $ff_surf, $ff_muted, $ff_surf, $ff_bg, $ff_surf, $ff_muted, $bright, $ff_muted, $ff_bg, $ff_bg, $ff_bg, $ff_surf, $ff_muted, $ff_acc, $ff_urg, $ff_bg, $ff_muted, $ff_surf, $ff_fg, $ph
inactive_colors=$ff_fg, $ff_surf, $ff_muted, $ff_surf, $ff_bg, $ff_surf, $ff_fg, $bright, $ff_fg, $ff_bg, $ff_bg, $ff_bg, $ff_surf, $ff_fg, $ff_acc, $ff_urg, $ff_bg, $ff_fg, $ff_surf, $ff_fg, $ph
EOF
}

CFG_ROOT="${XDG_CONFIG_HOME:-$HOME/.config}"

if [[ "$DARK_MODE" == "false" ]]; then
    GTK_DARK=0
    GTK_COLOR_SCHEME="prefer-light"
else
    GTK_DARK=1
    GTK_COLOR_SCHEME="prefer-dark"
fi
ADWAITA_THEME="Adwaita"

# Generate isolated GTK3 + GTK4 token files on top of built-in Adwaita.
write_managed_file "$CFG_ROOT/gtk-3.0/dwm-sky.css" <<EOF
/* Auto-generated by global-appearance-apply.sh for theme: $THEME_NAME */
@define-color theme_bg_color $BG;
@define-color theme_fg_color $FG;
@define-color theme_base_color $SURFACE;
@define-color theme_text_color $FG;
@define-color theme_selected_bg_color $ACCENT;
@define-color theme_selected_fg_color $ACCENT_FG;
@define-color theme_unfocused_bg_color $BG;
@define-color theme_unfocused_fg_color $DIM_FG;
@define-color theme_unfocused_base_color $SURFACE;
@define-color theme_unfocused_text_color $FG;
@define-color insensitive_bg_color $SURFACE;
@define-color insensitive_fg_color $DIM_FG;
@define-color borders $BORDER;
@define-color warning_color $WARNING;
@define-color error_color $URGENT;
@define-color success_color $SUCCESS;
@define-color window_bg_color $BG;
@define-color window_fg_color $FG;
@define-color view_bg_color $SURFACE;
@define-color view_fg_color $FG;
@define-color headerbar_bg_color $SURFACE;
@define-color headerbar_fg_color $FG;
@define-color card_bg_color $SURFACE;
@define-color card_fg_color $FG;
@define-color popover_bg_color $SURFACE;
@define-color popover_fg_color $FG;
@define-color dialog_bg_color $BG;
@define-color dialog_fg_color $FG;
@define-color accent_color $ACCENT;
@define-color accent_bg_color $ACCENT;
@define-color accent_fg_color $ACCENT_FG;

/* Override baked Adwaita hexes using the tokens above while preserving widget geometry. */
window, .background, window:backdrop, .background:backdrop {
    background-color: @theme_bg_color;
    color: @theme_fg_color;
}
.view, iconview, textview > text, treeview.view, flowbox, list, notebook > stack {
    background-color: @theme_base_color;
    color: @theme_text_color;
}
.sidebar, .sidebar:backdrop, assistant .sidebar, assistant .sidebar:backdrop {
    background-color: @theme_bg_color;
    color: @theme_fg_color;
    border-color: @borders;
}
.sidebar list, placessidebar list {
    background-color: transparent;
}
placessidebar row, stacksidebar row {
    color: @theme_fg_color;
}
placessidebar row:disabled, placessidebar row:backdrop:disabled {
    color: @insensitive_fg_color;
}
headerbar, headerbar:backdrop, .titlebar, .titlebar:backdrop,
menubar, menubar:backdrop, .menubar, .menubar:backdrop,
toolbar, toolbar:backdrop, .toolbar, .toolbar:backdrop, .inline-toolbar,
statusbar, actionbar, actionbar > revealer > box, messagedialog .titlebar {
    background-color: @headerbar_bg_color;
    background-image: none;
    color: @headerbar_fg_color;
    border-color: @borders;
}
infobar > revealer > box,
infobar.info > revealer > box, infobar.info:backdrop > revealer > box,
infobar.question > revealer > box, infobar.question:backdrop > revealer > box,
infobar.warning > revealer > box, infobar.warning:backdrop > revealer > box,
infobar.error > revealer > box, infobar.error:backdrop > revealer > box,
infobar.action:hover > revealer > box {
    background-color: @headerbar_bg_color;
    background-image: none;
    color: @headerbar_fg_color;
    border-color: @borders;
}
infobar.info > revealer > box label, infobar.info:backdrop > revealer > box label,
infobar.question > revealer > box label, infobar.question:backdrop > revealer > box label,
infobar.warning > revealer > box label, infobar.warning:backdrop > revealer > box label,
infobar.error > revealer > box label, infobar.error:backdrop > revealer > box label {
    color: @headerbar_fg_color;
}
infobar.warning > revealer > box {
    border-bottom-color: @warning_color;
}
infobar.error > revealer > box {
    border-bottom-color: @error_color;
}
notebook > header, notebook > header:backdrop {
    background-color: @theme_bg_color;
    border-color: @borders;
}
notebook > header > tabs > tab {
    color: @theme_unfocused_fg_color;
}
notebook > header > tabs > tab:hover,
notebook > header > tabs > tab:checked {
    color: @theme_fg_color;
}
notebook > header.top > tabs > tab:hover { box-shadow: inset 0 -4px @borders; }
notebook > header.bottom > tabs > tab:hover { box-shadow: inset 0 4px @borders; }
notebook > header.left > tabs > tab:hover { box-shadow: inset -4px 0 @borders; }
notebook > header.right > tabs > tab:hover { box-shadow: inset 4px 0 @borders; }
notebook > header.top > tabs > tab:checked { box-shadow: inset 0 -4px @accent_bg_color; }
notebook > header.bottom > tabs > tab:checked { box-shadow: inset 0 4px @accent_bg_color; }
notebook > header.left > tabs > tab:checked { box-shadow: inset -4px 0 @accent_bg_color; }
notebook > header.right > tabs > tab:checked { box-shadow: inset 4px 0 @accent_bg_color; }
button, button:backdrop {
    background-color: @theme_base_color;
    background-image: none;
    color: @theme_fg_color;
    border-color: @borders;
    text-shadow: none;
    -gtk-icon-shadow: none;
}
button:hover {
    background-color: $BTN_HOVER;
    background-image: none;
    color: @theme_fg_color;
    border-color: @accent_bg_color;
}
button:active, button:checked, button.suggested-action {
    background-color: @accent_bg_color;
    background-image: none;
    border-color: @accent_bg_color;
    color: @accent_fg_color;
}
button.destructive-action {
    background-color: @error_color;
    background-image: none;
    border-color: @error_color;
    color: @accent_fg_color;
}
button:disabled, button:backdrop:disabled,
button.suggested-action:disabled, button.destructive-action:disabled {
    background-color: @insensitive_bg_color;
    background-image: none;
    color: @insensitive_fg_color;
    border-color: @borders;
}
button.flat, button.flat:backdrop,
button.titlebutton, button.titlebutton:backdrop,
button.sidebar-button, button.sidebar-button:backdrop,
modelbutton.flat, modelbutton.flat:backdrop,
calendar.button, calendar.button:backdrop {
    background-color: transparent;
    background-image: none;
    border-color: transparent;
    box-shadow: none;
    color: @theme_fg_color;
}
button.flat:hover, button.titlebutton:hover, button.sidebar-button:hover,
modelbutton.flat:hover, calendar.button:hover {
    background-color: alpha(@theme_fg_color, 0.10);
    background-image: none;
    border-color: transparent;
    color: @theme_fg_color;
}
button.flat:active, button.flat:checked, button.titlebutton:active {
    background-color: alpha(@accent_bg_color, 0.25);
    background-image: none;
    border-color: transparent;
    color: @theme_fg_color;
}
button.flat:disabled, button.flat:backdrop:disabled,
button.titlebutton:disabled, button.sidebar-button:disabled,
modelbutton.flat:disabled, calendar.button:disabled {
    background-color: transparent;
    background-image: none;
    border-color: transparent;
    color: @insensitive_fg_color;
}
treeview.view header button, treeview.view header button:backdrop, treeview.view header button:hover {
    background-color: @headerbar_bg_color;
    background-image: none;
    color: @headerbar_fg_color;
    border-color: @borders;
}
separator, separator.sidebar, paned > separator, paned > separator:backdrop, paned > separator.wide {
    background-color: @borders;
    background-image: image(@borders);
}
scrollbar, scrollbar:backdrop, treeview ~ scrollbar.vertical {
    background-color: @theme_bg_color;
    border-color: @borders;
}
scrollbar slider {
    background-color: $MUTED;
}
scrollbar slider:hover, scrollbar slider:active {
    background-color: @accent_bg_color;
}
frame, frame > border, .frame, statusbar frame,
filechooser #pathbarbox, filechooser .dialog-action-box {
    border-color: @borders;
}
popover, popover.background, menu, .menu, .context-menu {
    background-color: @popover_bg_color;
    color: @popover_fg_color;
    border-color: @borders;
}
menu menuitem, .menu menuitem, .context-menu menuitem, popover modelbutton {
    color: @popover_fg_color;
}
menu menuitem:hover, .menu menuitem:hover, .context-menu menuitem:hover,
popover modelbutton:hover, popover modelbutton:selected {
    background-color: @theme_selected_bg_color;
    color: @theme_selected_fg_color;
}
menu menuitem:disabled, .menu menuitem:disabled, .context-menu menuitem:disabled,
popover modelbutton:disabled {
    color: @insensitive_fg_color;
}
menubar > menuitem, .menubar > menuitem {
    color: @headerbar_fg_color;
}
menubar > menuitem:hover, .menubar > menuitem:hover {
    box-shadow: inset 0 -3px @accent_bg_color;
    color: @accent_color;
}
menubar > menuitem:disabled, .menubar > menuitem:disabled {
    color: @insensitive_fg_color;
}
entry, entry:backdrop, spinbutton, spinbutton:backdrop,
combobox button.combo, combobox button.combo:backdrop {
    background-color: @theme_base_color;
    background-image: none;
    color: @theme_text_color;
    border-color: @borders;
}
entry:focus, spinbutton:focus, combobox button.combo:hover {
    border-color: @accent_bg_color;
}
entry:disabled, entry:backdrop:disabled,
spinbutton:disabled, spinbutton:backdrop:disabled,
combobox button.combo:disabled, combobox button.combo:backdrop:disabled {
    background-color: @insensitive_bg_color;
    background-image: none;
    color: @insensitive_fg_color;
    border-color: @borders;
}
spinbutton button {
    background-color: transparent;
    background-image: none;
    border-color: @borders;
    color: @theme_fg_color;
}
spinbutton button:disabled {
    color: @insensitive_fg_color;
}
switch {
    background-color: @theme_base_color;
    border-color: @borders;
    color: @theme_fg_color;
}
switch:checked {
    background-color: @accent_bg_color;
    border-color: @accent_bg_color;
    color: @accent_fg_color;
}
switch:disabled {
    background-color: @insensitive_bg_color;
    border-color: @borders;
    color: @insensitive_fg_color;
}
switch slider {
    background-color: @theme_fg_color;
    background-image: none;
    border-color: @borders;
}
check, radio {
    background-color: @theme_base_color;
    background-image: none;
    border-color: @borders;
    color: @theme_fg_color;
}
check:checked, radio:checked {
    background-color: @accent_bg_color;
    background-image: none;
    border-color: @accent_bg_color;
    color: @accent_fg_color;
}
check:disabled, radio:disabled {
    background-color: @insensitive_bg_color;
    background-image: none;
    border-color: @borders;
    color: @insensitive_fg_color;
}
scale trough, scale fill, progressbar trough, levelbar trough {
    background-color: @theme_base_color;
    border-color: @borders;
}
scale trough:disabled, progressbar trough:disabled {
    background-color: @insensitive_bg_color;
}
scale slider {
    background-color: @theme_fg_color;
    background-image: none;
    border-color: @borders;
}
scale slider:hover {
    background-color: @accent_bg_color;
    border-color: @accent_bg_color;
}
scale slider:disabled {
    background-color: @insensitive_fg_color;
}
scale > trough > highlight, progressbar > trough > progress, treeview.view.progressbar {
    background-color: @accent_bg_color;
    background-image: none;
    border-color: @accent_bg_color;
    color: @accent_fg_color;
}
*:selected, selection, row:selected, treeview.view:selected, flowboxchild:selected,
placessidebar row:selected, stacksidebar row:selected {
    background-color: @theme_selected_bg_color;
    color: @theme_selected_fg_color;
}
EOF
ensure_gtk_css_import "$CFG_ROOT/gtk-3.0/gtk.css"

write_managed_file "$CFG_ROOT/gtk-4.0/dwm-sky.css" <<EOF
/* Auto-generated by global-appearance-apply.sh for theme: $THEME_NAME */
:root {
    --window-bg-color: $BG;
    --window-fg-color: $FG;
    --view-bg-color: $SURFACE;
    --view-fg-color: $FG;
    --headerbar-bg-color: $SURFACE;
    --headerbar-fg-color: $FG;
    --headerbar-backdrop-color: $BG;
    --card-bg-color: $SURFACE;
    --card-fg-color: $FG;
    --popover-bg-color: $SURFACE;
    --popover-fg-color: $FG;
    --dialog-bg-color: $BG;
    --dialog-fg-color: $FG;
    --sidebar-bg-color: $SURFACE;
    --sidebar-fg-color: $FG;
    --sidebar-backdrop-color: $BG;
    --accent-bg-color: $ACCENT;
    --accent-fg-color: $ACCENT_FG;
    --accent-color: $ACCENT;
    --destructive-bg-color: $URGENT;
    --destructive-color: $URGENT;
    --success-bg-color: $SUCCESS;
    --success-color: $SUCCESS;
    --warning-bg-color: $WARNING;
    --warning-color: $WARNING;
    --error-bg-color: $URGENT;
    --error-color: $URGENT;
}

@define-color window_bg_color $BG;
@define-color window_fg_color $FG;
@define-color view_bg_color $SURFACE;
@define-color view_fg_color $FG;
@define-color headerbar_bg_color $SURFACE;
@define-color headerbar_fg_color $FG;
@define-color headerbar_backdrop_color $BG;
@define-color card_bg_color $SURFACE;
@define-color card_fg_color $FG;
@define-color popover_bg_color $SURFACE;
@define-color popover_fg_color $FG;
@define-color dialog_bg_color $BG;
@define-color dialog_fg_color $FG;
@define-color sidebar_bg_color $SURFACE;
@define-color sidebar_fg_color $FG;
@define-color sidebar_backdrop_color $BG;
@define-color accent_bg_color $ACCENT;
@define-color accent_fg_color $ACCENT_FG;
@define-color accent_color $ACCENT;
@define-color destructive_bg_color $URGENT;
@define-color success_bg_color $SUCCESS;
@define-color warning_bg_color $WARNING;
@define-color error_bg_color $URGENT;
@define-color theme_bg_color $BG;
@define-color theme_fg_color $FG;
@define-color theme_base_color $SURFACE;
@define-color theme_text_color $FG;
@define-color theme_selected_bg_color $ACCENT;
@define-color theme_selected_fg_color $ACCENT_FG;
@define-color borders $BORDER;

/* Color-only rules for plain GTK4 widgets (non-Libadwaita Default theme ignores CSS vars). */
window.background, .background {
    background-color: var(--window-bg-color);
    color: var(--window-fg-color);
}
.view, textview > text, listview, gridview, columnview {
    background-color: var(--view-bg-color);
    color: var(--view-fg-color);
}
headerbar, .titlebar, menubar, popover > contents, notebook > header {
    background-color: var(--headerbar-bg-color);
    background-image: none;
    color: var(--headerbar-fg-color);
    border-color: @borders;
}
notebook > header > tabs > tab:checked {
    background-color: var(--window-bg-color);
    color: var(--window-fg-color);
    box-shadow: inset 0 -2px var(--accent-bg-color);
}
notebook > stack, frame, .frame {
    background-color: var(--window-bg-color);
    border-color: @borders;
}
entry, text, spinbutton, dropdown > button, combobox button.combo, scale > trough {
    background-color: var(--view-bg-color);
    background-image: none;
    color: var(--view-fg-color);
    border-color: @borders;
}
button:checked, button.suggested-action, switch:checked,
checkbutton:checked > check, radiobutton:checked > radio,
scale > trough > highlight, progressbar > trough > progress {
    background-color: var(--accent-bg-color);
    background-image: none;
    border-color: var(--accent-bg-color);
    color: var(--accent-fg-color);
}
scrollbar slider {
    background-color: alpha(@theme_fg_color, 0.35);
}
scrollbar slider:hover, scrollbar slider:active {
    background-color: var(--accent-bg-color);
}
selection, row:selected, listview > row:selected, gridview > child:selected {
    background-color: var(--accent-bg-color);
    color: var(--accent-fg-color);
}
EOF
ensure_gtk_css_import "$CFG_ROOT/gtk-4.0/gtk.css"

rewrite_ini_key "$CFG_ROOT/gtk-3.0/settings.ini" Settings gtk-application-prefer-dark-theme "$GTK_DARK" || true
rewrite_ini_key "$CFG_ROOT/gtk-3.0/settings.ini" Settings gtk-theme-name "$ADWAITA_THEME" || true
if [[ -f "$CFG_ROOT/gtk-4.0/settings.ini" ]]; then
    rewrite_ini_key "$CFG_ROOT/gtk-4.0/settings.ini" Settings gtk-application-prefer-dark-theme "$GTK_DARK" || true
    # GTK4 has no Adwaita-dark theme dir; drop stale gtk-theme-name so Default + prefer-dark applies.
    if grep -qE '^[[:space:]]*gtk-theme-name[[:space:]]*=' "$CFG_ROOT/gtk-4.0/settings.ini"; then
        tmp_g4=$(mktemp "${CFG_ROOT}/gtk-4.0/settings.ini.tmp.XXXXXX")
        grep -vE '^[[:space:]]*gtk-theme-name[[:space:]]*=' "$CFG_ROOT/gtk-4.0/settings.ini" > "$tmp_g4" || true
        cat "$tmp_g4" > "$CFG_ROOT/gtk-4.0/settings.ini"
        rm -f "$tmp_g4"
    fi
fi
rewrite_flat_key "$HOME/.gtkrc-2.0" '^[[:space:]]*gtk-theme-name[[:space:]]*=' "gtk-theme-name=\"$ADWAITA_THEME\"" || true

if rewrite_flat_key "$CFG_ROOT/xsettingsd/xsettingsd.conf" '^[[:space:]]*Net/ThemeName[[:space:]]+' "Net/ThemeName \"$ADWAITA_THEME\""; then
    pkill -HUP -x xsettingsd 2>/dev/null || true
fi

if command -v gsettings >/dev/null 2>&1; then
    if gsettings writable org.gnome.desktop.interface color-scheme >/dev/null 2>&1; then
        gsettings set org.gnome.desktop.interface color-scheme "$GTK_COLOR_SCHEME" \
            || printf 'GSettings color-scheme update failed\n' >&2
    fi
    if gsettings writable org.gnome.desktop.interface gtk-theme >/dev/null 2>&1; then
        gsettings set org.gnome.desktop.interface gtk-theme "$ADWAITA_THEME" \
            || printf 'GSettings GTK theme update failed\n' >&2
    fi
fi

for qt_app in qt5ct qt6ct; do
    qt_conf="$CFG_ROOT/$qt_app/$qt_app.conf"
    [[ -f "$qt_conf" ]] || continue
    qt_scheme=""
    if [[ -n "$QT_COLOR_SCHEME" && -f "/usr/share/$qt_app/colors/$QT_COLOR_SCHEME.conf" ]]; then
        qt_scheme="/usr/share/$qt_app/colors/$QT_COLOR_SCHEME.conf"
    else
        qt_scheme="$CFG_ROOT/$qt_app/colors/dwm-sky.conf"
        write_qt_palette_file "$qt_scheme" || qt_scheme=""
    fi
    if [[ -n "$qt_scheme" ]]; then
        rewrite_ini_key "$qt_conf" Appearance color_scheme_path "$qt_scheme" || true
        qt_style=$(awk -F= '/^[[:space:]]*style[[:space:]]*=/{gsub(/^[[:space:]]+|[[:space:]]+$/, "", $2); print tolower($2); exit}' "$qt_conf" || true)
        if [[ "$qt_style" != kvantum* ]]; then
            rewrite_ini_key "$qt_conf" Appearance custom_palette true || true
        fi
        printf '%s color scheme updated: %s\n' "$qt_app" "$qt_scheme"
    fi
done

# Sync KDE/Dolphin color scheme (~/.local/share/color-schemes/DwmSky.colors + kdeglobals)
# while preserving existing user KDE settings.
KDE_GLOBALS="$CFG_ROOT/kdeglobals"
KDE_SCHEME_FILE="${XDG_DATA_HOME:-$HOME/.local/share}/color-schemes/DwmSky.colors"
python3 - "$KDE_GLOBALS" "$KDE_SCHEME_FILE" "$BG_RGB" "$SURFACE_RGB" "$FG_RGB" "$MUTED_RGB" "$ACCENT_RGB" "$ACCENT_FG_RGB" "$URGENT_RGB" "$SUCCESS_RGB" "$WARNING_RGB" <<'PY'
import configparser, os, sys, tempfile

kdeglobals_path, scheme_path, bg, surf, fg, muted, acc, acc_fg, urg, succ, warn = sys.argv[1:]

common_fg = {
    "DecorationFocus": acc,
    "DecorationHover": acc,
    "ForegroundActive": acc,
    "ForegroundInactive": muted,
    "ForegroundLink": acc,
    "ForegroundNegative": urg,
    "ForegroundNeutral": warn,
    "ForegroundNormal": fg,
    "ForegroundPositive": succ,
    "ForegroundVisited": acc,
}
color_sections = {
    "ColorEffects:Disabled": {
        "Color": muted, "ColorAmount": "0", "ColorEffect": "0",
        "ContrastAmount": "0.65", "ContrastEffect": "1",
        "IntensityAmount": "0.1", "IntensityEffect": "0",
    },
    "ColorEffects:Inactive": {
        "ChangeSelectionColor": "false", "Color": muted, "ColorAmount": "0.025",
        "ColorEffect": "2", "ContrastAmount": "0.1", "ContrastEffect": "2",
        "Enable": "true", "IntensityAmount": "0", "IntensityEffect": "0",
    },
    "Colors:Window": {"BackgroundNormal": bg, "BackgroundAlternate": surf, **common_fg},
    "Colors:View": {"BackgroundNormal": surf, "BackgroundAlternate": bg, **common_fg},
    "Colors:Button": {"BackgroundNormal": surf, "BackgroundAlternate": bg, **common_fg},
    "Colors:Tooltip": {"BackgroundNormal": surf, "BackgroundAlternate": bg, **common_fg},
    "Colors:Selection": {
        **common_fg,
        "BackgroundNormal": acc,
        "BackgroundAlternate": acc,
        "ForegroundNormal": acc_fg,
        "ForegroundInactive": acc_fg,
    },
}

def write_ini_atomic(path, mutate_fn, mode=0o600):
    cp = configparser.ConfigParser(interpolation=None)
    cp.optionxform = str
    if os.path.isfile(path):
        cp.read(path)
    mutate_fn(cp)
    parent = os.path.dirname(path)
    os.makedirs(parent, exist_ok=True)
    fd, tmp = tempfile.mkstemp(dir=parent, prefix=f".{os.path.basename(path)}.")
    try:
        with os.fdopen(fd, "w") as f:
            cp.write(f, space_around_delimiters=False)
        os.chmod(tmp, mode)
        os.replace(tmp, path)
    except Exception:
        os.unlink(tmp)
        raise

def apply_sections(cp, extra):
    for sec, items in {**color_sections, **extra}.items():
        if not cp.has_section(sec):
            cp.add_section(sec)
        for k, v in items.items():
            cp.set(sec, k, v)

write_ini_atomic(
    scheme_path,
    lambda cp: apply_sections(cp, {"General": {"ColorScheme": "DwmSky", "Name": "DwmSky"}, "KDE": {"contrast": "4"}}),
    mode=0o644,
)
write_ini_atomic(
    kdeglobals_path,
    lambda cp: apply_sections(cp, {"UiSettings": {"ColorScheme": "DwmSky"}, "General": {"ColorScheme": "DwmSky"}}),
    mode=0o600,
)
PY

# Sync CopyQ's built-in [Theme] color keys in a single pass if present.
COPYQ_CONF="$CFG_ROOT/copyq/copyq.conf"
if [[ -f "$COPYQ_CONF" ]]; then
    tmp_cq=$(mktemp "${COPYQ_CONF}.tmp.XXXXXX")
    if awk \
        -v bg="$BG" -v alt_bg="$SURFACE" -v fg="$FG" \
        -v edit_bg="$SURFACE" -v edit_fg="$FG" \
        -v sel_bg="$ACCENT" -v sel_fg="$ACCENT_FG" \
        -v find_bg="$WARNING" -v find_fg="$BG" \
        -v notes_bg="$SURFACE" -v notes_fg="$FG" \
        -v notif_bg="$SURFACE" -v notif_fg="$FG" \
        -v num_fg="$WARNING" -v num_sel_fg="$ACCENT_FG" '
        BEGIN {
            map["bg"]=bg; map["alt_bg"]=alt_bg; map["fg"]=fg;
            map["edit_bg"]=edit_bg; map["edit_fg"]=edit_fg;
            map["sel_bg"]=sel_bg; map["sel_fg"]=sel_fg;
            map["find_bg"]=find_bg; map["find_fg"]=find_fg;
            map["notes_bg"]=notes_bg; map["notes_fg"]=notes_fg;
            map["notification_bg"]=notif_bg; map["notification_fg"]=notif_fg;
            map["num_fg"]=num_fg; map["num_sel_fg"]=num_sel_fg;
            in_sec=0; found_sec=0;
        }
        /^[[:space:]]*\[.*\][[:space:]]*$/ {
            if (in_sec) {
                for (k in map) if (!(k in seen)) print k "=" map[k]
            }
            in_sec = ($0 ~ /^[[:space:]]*\[Theme\][[:space:]]*$/)
            if (in_sec) found_sec=1
            print
            next
        }
        in_sec && /^[[:space:]]*[^=]+=/ {
            line=$0
            sub(/^[[:space:]]+/, "", line)
            split(line, parts, /=/)
            key=parts[1]
            sub(/[[:space:]]+$/, "", key)
            if (key in map) {
                print key "=" map[key]
                seen[key]=1
                next
            }
        }
        { print }
        END {
            if (!found_sec) {
                print "[Theme]"
                for (k in map) print k "=" map[k]
            } else if (in_sec) {
                for (k in map) if (!(k in seen)) print k "=" map[k]
            }
        }
    ' "$COPYQ_CONF" > "$tmp_cq"; then
        cat "$tmp_cq" > "$COPYQ_CONF"
    fi
    rm -f "$tmp_cq"
fi

printf 'global-appearance-apply: processed theme %s\n' "$THEME_NAME"
