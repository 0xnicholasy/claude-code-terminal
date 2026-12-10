# Lessons

Rules a test or lint cannot check. Enforced rules live in `scripts/lint.sh`, the test suites and code comments at the point of use.

- Live-process safety: anything that demotes, signals, hibernates or resumes a session may only touch `claude` processes it started itself, in scratch dirs under `$TMPDIR/ccterm-test/`. Real sessions are read only (pid, RSS, CPU). Use `scripts/fleet.sh` for a throwaway fleet, and pass `--allow-pids "$(scripts/fleet.sh allow-pids)"` to any ccgovd run that governs it.
- Live checks run from a terminal outside ClaudeTerm, after quitting any installed ClaudeTerm: both copies share `layout.json` and ccgovd. A session inside a ClaudeTerm pane must not quit or relaunch that ClaudeTerm.
- `screencapture -l<id>`: pick the window by its bounds; the app also owns a hidden 500x500 window and menu-bar windows.
