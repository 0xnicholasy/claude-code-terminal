#!/bin/bash
# Checks scripts/fleet.sh against a stub claude (no real sessions, no network): `start` piped into
# `tail` returns without waiting for the sessions, `allow-pids` prints the form `--allow-pids` takes,
# and `stop` leaves no fleet process behind. macOS only (script(1) flags, proc layout).
set -euo pipefail
FLEET="$(cd "$(dirname "$0")" && pwd)/fleet.sh"
WORK=$(mktemp -d)
export TMPDIR="$WORK/" CCTERM_CLAUDE_PATH="$WORK/claude" FLEET_SETTLE_SECONDS=3   # time for script(1) and the stub to appear on a loaded runner
cleanup() { "$FLEET" stop >/dev/null 2>&1 || true; pkill -f "$CCTERM_CLAUDE_PATH" 2>/dev/null || true; rm -r "$WORK"; }
trap cleanup EXIT
fail() { echo "FAIL $1"; exit 1; }

# A compiled stub keeps "$CCTERM_CLAUDE_PATH --resume <uuid>" as its own argv, which fleet.sh matches on.
cc -x c -o "$CCTERM_CLAUDE_PATH" - <<'C'
#include <string.h>
#include <unistd.h>
int main(int argc, char **argv) {
    for (int i = 1; i < argc; i++) if (strcmp(argv[i], "-p") == 0) return 0;
    sleep(30);
    return 0;
}
C

started=$(date +%s)
rows=$("$FLEET" start 2 | tail -n 2)
elapsed=$(( $(date +%s) - started ))
[ "$elapsed" -lt 15 ] || fail "start | tail took ${elapsed}s: a backgrounded session holds the pipe"
echo "ok   start | tail returned in ${elapsed}s"

[ "$(printf '%s\n' "$rows" | grep -c '^[0-9][0-9]* ')" -eq 2 ] || fail "pids rows: $rows"
allow=$("$FLEET" allow-pids)
[[ "$allow" =~ ^[0-9]+,[0-9]+$ ]] || fail "allow-pids printed '$allow'"
echo "ok   allow-pids printed $allow"

"$FLEET" stop
sleep 1
if pgrep -f "$CCTERM_CLAUDE_PATH" >/dev/null; then fail "stop left fleet processes running"; fi
echo "ok   stop left no fleet process"
echo "fleet-selftest: ok"
