#!/bin/bash
# test-install.sh — Integration test for dwm-sky TOML config loading
#
# Simulates a fresh install in an isolated $HOME under /tmp, starts dwm
# against a headless Xvfb display, and checks whether it stays alive and
# loads (or falls back) correctly across scenarios:
#   1. Normal         – both user and default configs present
#   2. Missing        – user config dir absent, only defaults present (fallback)
#   3. Invalid        – user TOML is malformed                       (fallback)
#   4. No configs     – neither user nor default dir present         (hardcoded)
#   5. Bad display    – deliberately failing startup must fail check (negative)
#
# Usage:  bash debug/test-install.sh
#         (run from the repo root, or any directory)

set -euo pipefail

REPO_DIR="$(CDPATH='' cd "$(dirname "$0")/.." && pwd)"
DWM_BIN="$REPO_DIR/dwm"
DWM_HANG_SECS="${DWM_HANG_SECS:-3}"  # how long dwm must remain alive

PASS=0; FAIL=0
XVFB_PID=""
TEST_TMPDIR="$(mktemp -d /tmp/dwm-test-XXXXXX)"

log()  { printf '\033[0;36m[TEST]\033[0m  %s\n' "$1"; }
ok()   { printf '\033[0;32m[PASS]\033[0m  %s\n' "$1"; PASS=$((PASS+1)); }
fail() { printf '\033[0;31m[FAIL]\033[0m  %s\n' "$1"; FAIL=$((FAIL+1)); }
sep()  { echo "──────────────────────────────────────────────────────────"; }

cleanup() {
    if [ -n "$XVFB_PID" ]; then
        kill "$XVFB_PID" 2>/dev/null || true
        wait "$XVFB_PID" 2>/dev/null || true
    fi
    rm -rf "$TEST_TMPDIR"
}
trap cleanup EXIT INT TERM

# ── Prerequisites ─────────────────────────────────────────────────────────────
if [ ! -x "$DWM_BIN" ]; then
    echo "ERROR: dwm binary not found at $DWM_BIN — run 'make' first."
    exit 1
fi
if ! command -v Xvfb &>/dev/null; then
    echo "ERROR: Xvfb not found. Install xorg-server-xvfb / xvfb."
    exit 1
fi
if ! command -v xdpyinfo &>/dev/null; then
    echo "ERROR: xdpyinfo not found. Install xorg-xdpyinfo / x11-utils."
    exit 1
fi

# Pick a free display number
DISP=:97
for d in :97 :98 :99 :100; do
    if ! xdpyinfo -display "$d" &>/dev/null 2>&1; then
        DISP="$d"; break
    fi
done

start_xvfb() {
    Xvfb "$DISP" -screen 0 800x600x24 &>"$TEST_TMPDIR/xvfb.log" &
    XVFB_PID=$!
    sleep 0.4
    if ! kill -0 "$XVFB_PID" 2>/dev/null; then
        echo "ERROR: Xvfb failed to start (see $TEST_TMPDIR/xvfb.log)."
        cat "$TEST_TMPDIR/xvfb.log" >&2 || true
        exit 1
    fi
}

# ── Helper: run dwm in an isolated HOME ───────────────────────────────────────
# $1 = scenario name
# $2 = fake HOME dir
# $3 = optional DISPLAY override (default: $DISP)
# Sets LAST_LOG and LAST_RC (124 = stayed alive until timeout).
LAST_LOG=""
LAST_RC=0
run_dwm() {
    local name="$1" fake_home="$2" disp="${3:-$DISP}"
    LAST_LOG="$TEST_TMPDIR/${name// /-}.log"
    LAST_RC=0
    set +e
    DISPLAY="$disp" HOME="$fake_home" XDG_CONFIG_HOME="$fake_home/.config" \
        XDG_DATA_HOME="$fake_home/.local/share" \
        timeout "$DWM_HANG_SECS" "$DWM_BIN" >"$LAST_LOG" 2>&1
    LAST_RC=$?
    set -e
}

seed_defaults() {
    local fake_home="$1"
    local def_dir="$fake_home/.local/share/dwm-sky/config"
    mkdir -p "$def_dir"
    cp "$REPO_DIR/config/hotkeys.toml"      "$def_dir/hotkeys.toml"
    cp "$REPO_DIR/config/themes.toml"       "$def_dir/themes.toml"
    cp "$REPO_DIR/config/window-rules.toml" "$def_dir/window-rules.toml"
}

seed_user() {
    local fake_home="$1"
    local usr_dir="$fake_home/.config/dwm-sky"
    mkdir -p "$usr_dir"
    cp "$REPO_DIR/config/hotkeys.toml"      "$usr_dir/hotkeys.toml"
    cp "$REPO_DIR/config/themes.toml"       "$usr_dir/themes.toml"
    cp "$REPO_DIR/config/window-rules.toml" "$usr_dir/window-rules.toml"
}

has_crash() {
    local log="$1"
    grep -qiE "segfault|segmentation fault|double free|abort|assertion failed" "$log" 2>/dev/null
}

dwm_ran_ok() {
    local log="$1" rc="$2"
    # timeout returns 124 when dwm stays alive for the full duration.
    # Any other exit status means dwm exited early or crashed.
    if [ "$rc" -ne 124 ]; then
        return 1
    fi
    if grep -qE "cannot open display|Xlib: connection refused|no fonts could be loaded" "$log" 2>/dev/null; then
        return 1
    fi
    if has_crash "$log"; then
        return 1
    fi
    return 0
}

# ─────────────────────────────────────────────────────────────────────────────
# START
# ─────────────────────────────────────────────────────────────────────────────
echo ""
echo "╔════════════════════════════════════════════╗"
echo "║   dwm-sky TOML config integration test     ║"
echo "╚════════════════════════════════════════════╝"
echo ""
log "dwm binary : $DWM_BIN"
log "Xvfb display: $DISP"
log "Hang timeout: ${DWM_HANG_SECS}s"
echo ""

start_xvfb

# ─────────────────────────────────────────────────────────────────────────────
# Scenario 1: Normal — user + default configs present
# ─────────────────────────────────────────────────────────────────────────────
sep
log "Scenario 1: both user and default configs present"
FAKE1="$TEST_TMPDIR/home1"
seed_defaults "$FAKE1"
seed_user     "$FAKE1"

run_dwm "normal" "$FAKE1"
head -20 "$LAST_LOG"
if dwm_ran_ok "$LAST_LOG" "$LAST_RC" \
   && grep -qE "loaded [0-9]+ keybinds from hotkeys config" "$LAST_LOG" \
   && grep -q "loaded theme from config" "$LAST_LOG" \
   && grep -qE "loaded [0-9]+ window rules from config" "$LAST_LOG" \
   && ! grep -q "falling back to default" "$LAST_LOG"; then
    ok "Scenario 1 PASSED — dwm stayed alive (${DWM_HANG_SECS}s) and loaded user configs"
else
    fail "Scenario 1 FAILED (rc=$LAST_RC) — see $LAST_LOG"
fi

# ─────────────────────────────────────────────────────────────────────────────
# Scenario 2: Missing user config — only defaults present → fallback
# ─────────────────────────────────────────────────────────────────────────────
sep
log "Scenario 2: user config dir absent (fallback to defaults expected)"
FAKE2="$TEST_TMPDIR/home2"
mkdir -p "$FAKE2"
seed_defaults "$FAKE2"

run_dwm "missing-user" "$FAKE2"
head -20 "$LAST_LOG"
if dwm_ran_ok "$LAST_LOG" "$LAST_RC" \
   && grep -q "missing user hotkeys — falling back to default hotkeys" "$LAST_LOG" \
   && grep -q "missing user themes — falling back to default themes" "$LAST_LOG" \
   && grep -q "missing user rules — falling back to default rules" "$LAST_LOG" \
   && grep -qE "loaded [0-9]+ keybinds from hotkeys config" "$LAST_LOG" \
   && grep -q "loaded theme from config" "$LAST_LOG" \
   && grep -qE "loaded [0-9]+ window rules from config" "$LAST_LOG"; then
    ok "Scenario 2 PASSED — dwm stayed alive and fell back to all default configs"
else
    fail "Scenario 2 FAILED (rc=$LAST_RC) — see $LAST_LOG"
fi

# ─────────────────────────────────────────────────────────────────────────────
# Scenario 3: Invalid TOML in user configs → rejected & fallback to defaults
# ─────────────────────────────────────────────────────────────────────────────
sep
log "Scenario 3: malformed user TOML (fallback to defaults expected)"
FAKE3="$TEST_TMPDIR/home3"
seed_defaults "$FAKE3"
seed_user     "$FAKE3"
printf '[[invalid\nthis is not valid toml ===\n' > "$FAKE3/.config/dwm-sky/themes.toml"
printf '[[invalid\n'                              > "$FAKE3/.config/dwm-sky/hotkeys.toml"
printf 'rules = [\n  unclosed_garbage\n'          > "$FAKE3/.config/dwm-sky/window-rules.toml"

run_dwm "bad-toml" "$FAKE3"
head -20 "$LAST_LOG"
if dwm_ran_ok "$LAST_LOG" "$LAST_RC" \
   && grep -q "invalid user hotkeys — falling back to default hotkeys" "$LAST_LOG" \
   && grep -q "invalid user themes — falling back to default themes" "$LAST_LOG" \
   && grep -q "invalid user rules — falling back to default rules" "$LAST_LOG" \
   && grep -qE "loaded [0-9]+ keybinds from hotkeys config" "$LAST_LOG" \
   && grep -q "loaded theme from config" "$LAST_LOG" \
   && grep -qE "loaded [0-9]+ window rules from config" "$LAST_LOG"; then
    ok "Scenario 3 PASSED — malformed TOML rejected and defaults loaded"
else
    fail "Scenario 3 FAILED (rc=$LAST_RC) — see $LAST_LOG"
fi

# ─────────────────────────────────────────────────────────────────────────────
# Scenario 4: No configs at all — should stay alive with hardcoded defaults
# ─────────────────────────────────────────────────────────────────────────────
sep
log "Scenario 4: no configs at all (hardcoded Nord fallback expected)"
FAKE4="$TEST_TMPDIR/home4"
mkdir -p "$FAKE4"

run_dwm "no-configs" "$FAKE4"
head -20 "$LAST_LOG"
if dwm_ran_ok "$LAST_LOG" "$LAST_RC" \
   && grep -q "cannot load hotkeys (no user or default config)" "$LAST_LOG" \
   && grep -q "cannot load themes (no user or default config)" "$LAST_LOG" \
   && grep -q "cannot load rules (no user or default config)" "$LAST_LOG"; then
    ok "Scenario 4 PASSED — dwm stayed alive with zero config files"
else
    fail "Scenario 4 FAILED (rc=$LAST_RC) — see $LAST_LOG"
fi

# ─────────────────────────────────────────────────────────────────────────────
# Scenario 5: Negative test — deliberately failing startup must fail dwm_ran_ok
# ─────────────────────────────────────────────────────────────────────────────
sep
log "Scenario 5: deliberately failing startup (invalid DISPLAY)"
FAKE5="$TEST_TMPDIR/home5"
mkdir -p "$FAKE5"
run_dwm "bad-display" "$FAKE5" ":250"
if ! dwm_ran_ok "$LAST_LOG" "$LAST_RC" && [ "$LAST_RC" -ne 124 ]; then
    ok "Scenario 5 PASSED — early exit detected (rc=$LAST_RC)"
else
    fail "Scenario 5 FAILED — failing startup was not detected (rc=$LAST_RC)"
fi

# ─────────────────────────────────────────────────────────────────────────────
# Summary
# ─────────────────────────────────────────────────────────────────────────────
sep
echo ""
printf "Results: \033[0;32m%d passed\033[0m  \033[0;31m%d failed\033[0m\n" "$PASS" "$FAIL"
echo ""
[ "$FAIL" -eq 0 ] && exit 0 || exit 1
