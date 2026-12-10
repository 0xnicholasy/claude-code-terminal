#!/bin/bash
# Proves every scripts/lint.sh rule fires on a planted violation, passes on clean code, and honours lint-allow.
set -euo pipefail
LINT="$(cd "$(dirname "$0")" && pwd)/lint.sh"
WORK=$(mktemp -d)
trap 'rm -r "$WORK"' EXIT
failures=0

plant() { # $1 = case name, $2 = expected rule id ("" = must pass), $3 = file (default App/Sources/ClaudeTerm/Planted.swift), stdin = its source
  local dir="$WORK/$1" file="${3:-App/Sources/ClaudeTerm/Planted.swift}" out rc
  mkdir -p "$dir/App/Sources/ClaudeTerm" "$dir/$(dirname "$file")"
  echo "enum Seed {}" > "$dir/App/Sources/ClaudeTerm/Seed.swift"   # lint needs at least one App source
  cat > "$dir/$file"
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
FLAG=$'\xf0\x9f\x87\xba\xf0\x9f\x87\xb8'  # U+1F1FA U+1F1F8, a flag (regional indicators)
KEYCAP=$'1\xef\xb8\x8f\xe2\x83\xa3'  # 1, VS16, U+20E3: a keycap
BADUTF8=$'\xe9'           # a lone Latin-1 byte, invalid UTF-8

plant clean "" <<EOF
let label = "$COPYRIGHT 2026, $CHECKMARK synced"
let n = Int("4") ?? 0
let s = value as? String
config.withCustom("window-padding-x", "12")
config.withCustom("cursor-style", "block")
config.withCustom("background-opacity", "0.9")
_ = state.sendKey(key)
EOF
plant emoji no-emoji <<EOF
let done = "Done $EMOJI"
EOF
plant flag no-emoji <<EOF
let where = "$FLAG"
EOF
plant keycap no-emoji <<EOF
let one = "$KEYCAP"
EOF
plant invalid-utf8 no-emoji <<EOF
let s = "caf$BADUTF8"
EOF
plant emoji-in-script no-emoji scripts/planted.sh <<EOF
echo "done $EMOJI"
EOF
plant force-cast-ccgovd no-force-cast ccgovd/Sources/CCGovCore/Planted.swift <<'EOF'
let s = value as! String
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
plant paste-allowed "" <<'EOF'
state.paste(text: clip) // lint-allow: user-initiated Cmd-V paste
EOF

if [ "$failures" -ne 0 ]; then echo "lint-selftest: $failures case(s) failed"; exit 1; fi
echo "lint-selftest: ok"
