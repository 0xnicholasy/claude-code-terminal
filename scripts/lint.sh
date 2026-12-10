#!/bin/bash
# Mechanical code rules for ClaudeTerm and ccgovd. CI runs this on every PR; scripts/lint-selftest.sh
# proves each rule fires on a planted violation.
# Usage: scripts/lint.sh [root]   (default: the repo root). Exit 1 on any violation.
# Escape hatch for one line: append `// lint-allow: <reason>`.
set -euo pipefail
ROOT="${1:-$(cd "$(dirname "$0")/.." && pwd)}"
cd "$ROOT"

status=0
report() { # $1 = rule id, $2 = why, $3 = offending lines (file:line: text)
  local hits
  hits=$(printf '%s\n' "$3" | grep -v -e 'lint-allow:' -e '^$' || true)
  if [ -n "$hits" ]; then
    printf '%s: %s\n%s\n\n' "$1" "$2" "$hits"
    status=1
  fi
}

code_files() { # Swift and shell sources, excluding SwiftPM build output
  local d
  for d in App/Sources App/Tests ccgovd/Sources ccgovd/Tests Protocol/Sources Protocol/Tests scripts ccgovd/scripts; do
    if [ -d "$d" ]; then find "$d" -name .build -prune -o -type f \( -name '*.swift' -o -name '*.sh' \) ! -name 'lint*.sh' -print; fi
  done
}
app_sources() { if [ -d App/Sources ]; then find App/Sources -type f -name '*.swift' -print; fi; }

grep_files() { # $1 = extended regex, rest = files; prints file:line: text
  local re=$1; shift
  grep -nHE -- "$re" "$@" || true
}

CODE=(); APP=()   # bash 3.2 (macOS) has no mapfile
while IFS= read -r f; do CODE+=("$f"); done < <(code_files)
while IFS= read -r f; do APP+=("$f"); done < <(app_sources)
if [ ${#CODE[@]} -eq 0 ] || [ ${#APP[@]} -eq 0 ]; then echo "lint: no sources under $ROOT" >&2; exit 2; fi

# no-emoji: emoji in code and UI strings. Icons are SF Symbols. Copyright and trademark signs are allowed.
# Flags (regional indicators) and keycaps (U+20E3) are not Extended_Pictographic, so they are listed too.
# A file perl cannot decode (invalid UTF-8) fails the lint instead of silently ending the scan.
emoji_hits=$(perl -CSD -ne 'print "$ARGV:$.: $_" if /[^\P{Extended_Pictographic}\x{00A9}\x{00AE}\x{2122}]|\p{Regional_Indicator}|\x{20E3}/; close ARGV if eof' "${CODE[@]}" 2>&1) || {
  printf 'no-emoji: scan failed (invalid UTF-8?)\n%s\n\n' "$emoji_hits"; status=1; emoji_hits=""; }
report no-emoji "no emoji in code; use SF Symbols for icons" "$emoji_hits"

# no-force-cast: `as!` and `try!` crash on bad input. Use `as?`, `try?` or do-catch, or justify with lint-allow.
report no-force-cast "no force cast or force try without a lint-allow justification" \
  "$(grep_files '(^|[^[:alnum:]_])(as|try)!' "${CODE[@]}")"

# ghostty-theme-colours: libghostty-spm applies the theme after the builder config, so colour keys set with
# withCustom are silently overwritten. Colours go in the TerminalTheme passed to TerminalController(theme:).
report ghostty-theme-colours "set colours in Pane.theme (TerminalTheme), not with withCustom" \
  "$(grep_files 'withCustom\("([a-z-]*colou?r[a-z-]*|background|foreground|selection-(fore|back)ground|cursor-text|palette)"' "${APP[@]}")"

# pane-key-path-only: paste(text:) is a bracketed paste, so a prompt answer sent that way lands as pasted
# text. Text into a pane goes through TerminalViewState.sendKey.
report pane-key-path-only "send input to a pane with sendKey, never paste(text:)" \
  "$(grep_files '(^|[^[:alnum:]_])paste\(text:' "${APP[@]}")"

if [ "$status" -eq 0 ]; then echo "lint: ok (${#CODE[@]} files)"; fi
exit "$status"
