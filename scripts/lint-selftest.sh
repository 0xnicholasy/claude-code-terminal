#!/bin/bash
# Proves every scripts/lint.sh rule fires on a planted violation, passes on clean code, and honours lint-allow.
set -euo pipefail
LINT="$(cd "$(dirname "$0")" && pwd)/lint.sh"
WORK=$(mktemp -d)
trap 'rm -r "$WORK"' EXIT
failures=0

plant() { # $1 = case name, $2 = expected rule id ("" = must pass), stdin = Swift source for App/Sources
  local dir="$WORK/$1" out rc
  mkdir -p "$dir/App/Sources/ClaudeTerm"
  cat > "$dir/App/Sources/ClaudeTerm/Planted.swift"
  rc=0; out=$("$LINT" "$dir" 2>&1) || rc=$?
  if [ -z "$2" ]; then
    if [ "$rc" -ne 0 ]; then echo "FAIL $1: expected a pass, got exit $rc"; echo "$out"; failures=$((failures + 1)); return; fi
  elif [ "$rc" -ne 1 ] || ! grep -q "^$2:" <<<"$out"; then
    echo "FAIL $1: expected rule $2 to fire, got exit $rc"; echo "$out"; failures=$((failures + 1)); return
  fi
  echo "ok   $1"
}

# Non-ASCII glyphs are written as byte escapes so this file itself stays plain ASCII.
COPYRIGHT=$'\xc2\xa9'      # U+00A9, allowed
CHECKMARK=$'\xe2\x9c\x93'  # U+2713, a plain dingbat, allowed
EMOJI=$'\xe2\x9c\x85'      # U+2705, an emoji

plant clean "" <<EOF
let label = "$COPYRIGHT 2026, $CHECKMARK synced"
let n = Int("4") ?? 0
let s = value as? String
config.withCustom("window-padding-x", "12")
_ = state.sendKey(key)
EOF
plant emoji no-emoji <<EOF
let done = "Done $EMOJI"
EOF
plant force-cast no-force-cast <<'EOF'
let s = value as! String
EOF
plant force-try no-force-cast <<'EOF'
let d = try! Data(contentsOf: url)
EOF
plant force-cast-allowed "" <<'EOF'
let s = value as! String // lint-allow: value is always a String here
EOF
plant theme-selection ghostty-theme-colours <<'EOF'
config.withCustom("selection-background", "5A3E33")
EOF
plant theme-background ghostty-theme-colours <<'EOF'
config.withCustom("background", "262624")
EOF
plant theme-cursor ghostty-theme-colours <<'EOF'
config.withCustom("cursor-color", "D97757")
EOF
plant paste pane-key-path-only <<'EOF'
state.paste(text: "1")
EOF

if [ "$failures" -ne 0 ]; then echo "lint-selftest: $failures case(s) failed"; exit 1; fi
echo "lint-selftest: ok"
