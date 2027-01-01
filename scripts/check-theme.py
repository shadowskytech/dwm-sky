#!/usr/bin/env python3
"""Validate generated GTK3/GTK4 color-only dwm-sky.css (no widget selectors, WCAG >= 4.5, CssProvider parse)."""

from pathlib import Path
import re
import subprocess
import sys

CFG = Path.home() / ".config"
CHECKS = [
    ("3.0", CFG / "gtk-3.0" / "dwm-sky.css", False),
    ("4.0", CFG / "gtk-4.0" / "dwm-sky.css", True),
]
PAIRS = [
    ("window_fg_color", "window_bg_color"),
    ("view_fg_color", "view_bg_color"),
    ("headerbar_fg_color", "headerbar_bg_color"),
    ("accent_fg_color", "accent_bg_color"),
]


def rel_lum(h: str) -> float:
    def ch(x: int) -> float:
        c = x / 255.0
        return c / 12.92 if c <= 0.03928 else ((c + 0.055) / 1.055) ** 2.4
    return 0.2126 * ch(int(h[1:3], 16)) + 0.7152 * ch(int(h[3:5], 16)) + 0.0722 * ch(int(h[5:7], 16))


def contrast(a: str, b: str) -> float:
    hi, lo = sorted((rel_lum(a), rel_lum(b)), reverse=True)
    return (hi + 0.05) / (lo + 0.05)


def check_css_parse(ver: str, path: Path) -> str | None:
    code = (
        "import gi, sys\n"
        f"gi.require_version('Gtk', '{ver}')\n"
        "from gi.repository import Gtk\n"
        "errs = []\n"
        "p = Gtk.CssProvider()\n"
        "p.connect('parsing-error', lambda _p, _s, e: errs.append(str(e)))\n"
        "p.load_from_path(sys.argv[1])\n"
        "if errs: print('; '.join(errs)); sys.exit(1)\n"
    )
    res = subprocess.run([sys.executable, "-c", code, str(path)], capture_output=True, text=True)
    if res.returncode == 0:
        return None
    if "ModuleNotFoundError" in res.stderr or "Namespace Gtk not available" in res.stderr:
        return f"SKIP({ver}: PyGObject/GTK {ver} unavailable)"
    return (res.stdout + res.stderr).strip() or f"GTK {ver} parse failed"


def main() -> int:
    errors = []
    notes = []
    for ver, path, allow_root in CHECKS:
        if not path.is_file():
            errors.append(f"missing: {path}")
            continue
        text = path.read_text()
        blocks = re.findall(r"([^\n{]*)\{", text)
        bad_blocks = [b.strip() for b in blocks if not (allow_root and b.strip() == ":root")]
        if bad_blocks:
            errors.append(f"{path}: unexpected selector block(s): {bad_blocks}")

        colors = {k: v for k, v in re.findall(r"@define-color\s+(\w+)\s+(#[0-9a-fA-F]{6})\s*;", text)}
        for fg, bg in PAIRS:
            if fg not in colors or bg not in colors:
                errors.append(f"{path}: missing color token {fg} or {bg}")
                continue
            ratio = contrast(colors[fg], colors[bg])
            if ratio < 4.5:
                errors.append(f"{path}: low contrast {fg}/{bg} = {ratio:.2f}:1 (<4.5)")

        parse_err = check_css_parse(ver, path)
        if parse_err and parse_err.startswith("SKIP("):
            notes.append(parse_err)
        elif parse_err:
            errors.append(f"{path}: {parse_err}")

    if errors:
        for e in errors:
            print(f"FAIL: {e}", file=sys.stderr)
        return 1
    suffix = f" ({', '.join(notes)})" if notes else ""
    print(f"OK: GTK3/GTK4 color tokens, WCAG >= 4.5:1, and CssProvider parse passed{suffix}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
