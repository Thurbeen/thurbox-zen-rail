#!/usr/bin/env bash
set -euo pipefail

REPO=$(cd "$(dirname "$0")/.." && pwd)
OUT=$(mkdir -p "${1:?usage: demo/record.sh <output dir>}" && cd "$1" && pwd)
FONT_DIR=${FONT_DIR:-/usr/share/fonts/TTF}
FONT_FAMILY=${FONT_FAMILY:-JetBrains Mono}
COLS=140
ROWS=36

for tool in agg ffmpeg python3 tmux thurbox thurbox-cli fleet; do
  command -v "$tool" >/dev/null || {
    echo "missing: $tool" >&2
    exit 2
  }
done

# shellcheck source=tests/sandbox.sh
. "$REPO/tests/sandbox.sh"
sandbox_init
FRAMES="$S/frames"
mkdir -p "$FRAMES" "$XDG_CONFIG_HOME/thurbox"
printf '{"theme": "doom"}\n' >"$XDG_CONFIG_HOME/thurbox/interface.json"

stop_recording() {
  if [ -f "$S/recorder.pid" ]; then kill "$(cat "$S/recorder.pid")" 2>/dev/null || true; fi
}
trap 'stop_recording; sandbox_teardown' EXIT

add_session rate-limit "printf 'Editing src/limiter.rs\n'; fleet signal working '{}'"
add_session auth-refactor "printf 'Wants: psql \$DB -f migrations/0042_tokens.sql\n'; fleet signal blocked '{}'"
add_session flaky-e2e "printf 'Running the e2e suite\n'; fleet signal working '{}'"
add_session deps-bump "printf 'Bumping dependencies\n'; fleet signal working '{}'; (while [ ! -f \"\$HOME/cue-deps-bump\" ]; do sleep 0.2; done; printf 'Wants: npm install --force\n'; fleet signal blocked '{}') &"

start_thurbox "$COLS" "$ROWS"
for name in rate-limit auth-refactor flaky-e2e deps-bump; do
  wait_for "$name" "the $name session did not appear"
done
install_mod "$REPO"
focus_session auth-refactor
sleep 3

record() {
  local started
  started=$(date +%s%N)
  while :; do
    tmux -L "$SOCK" capture-pane -p -e -t zen >"$FRAMES/$((($(date +%s%N) - started) / 1000000)).ansi"
    sleep 0.1
  done
}
record &
echo "$!" >"$S/recorder.pid"

sleep 2.5
keys F9
wait_for "  ≡  " "F9 did not open the rail"
sleep 2.5
touch "$HOME/cue-deps-bump"
wait_for "deps-bump needs you" "no toast for deps-bump"
sleep 3
keys M-j
wait_for "deps-bump (claude-code)" "alt+j did not go to deps-bump"
sleep 3
keys M-j
wait_for "auth-refactor (claude-code)" "alt+j did not go back"
sleep 2
row=$(rail_row_named flaky-e2e)
point_at "$row"
wait_for "flaky-e2e · " "pointing at flaky-e2e shows no label"
sleep 1.8
click_on "$row"
wait_for "flaky-e2e (claude-code)" "a click did not open flaky-e2e"
sleep 2
row=$(rail_row_named auth-refactor)
point_at "$row"
sleep 1.2
click_on "$row"
wait_for "auth-refactor (claude-code)" "a click did not open auth-refactor"
sleep 1.5
click_on "$row"
wait_for "esc close" "a second click did not open the peek card"
sleep 3
keys Escape
sleep 1.5
keys C-p
wait_for "type to filter commands" "the Ctrl+P palette did not open"
sleep 0.8
keys -l "peek at another"
wait_for "zen rail: peek" "the Ctrl+P palette does not offer the peek"
sleep 1.2
keys Enter
wait_for "esc close" "the peek card did not open"
sleep 3
keys j
sleep 2
keys Escape
sleep 1.5
keys F9
wait_for "Sessions" "F9 did not bring the list back"
sleep 3
stop_recording
sleep 0.3

python3 - "$FRAMES" "$S/demo.cast" "$COLS" "$ROWS" <<'PY'
import json, os, sys
frames, out, cols, rows = sys.argv[1:5]
stamps = sorted(int(name[:-5]) for name in os.listdir(frames) if name.endswith(".ansi"))
with open(out, "w", encoding="utf-8") as cast:
    cast.write(json.dumps({"version": 2, "width": int(cols), "height": int(rows)}) + "\n")
    last = None
    for stamp in stamps:
        with open(os.path.join(frames, f"{stamp}.ansi"), encoding="utf-8", errors="replace") as f:
            screen = f.read().rstrip("\n")
        if screen == last:
            continue
        last = screen
        payload = "\x1b[H\x1b[2J" + "\r\n".join(screen.split("\n")) + "\x1b[?25l"
        cast.write(json.dumps([stamp / 1000, "o", payload]) + "\n")
PY

agg --font-dir "$FONT_DIR" --font-family "$FONT_FAMILY" --font-size 16 \
  --last-frame-duration 2 "$S/demo.cast" "$OUT/demo.gif" >/dev/null
ffmpeg -y -loglevel error -i "$OUT/demo.gif" -movflags +faststart -pix_fmt yuv420p \
  -vf "scale=trunc(iw/2)*2:trunc(ih/2)*2" "$OUT/demo.mp4"
printf 'wrote %s and %s\n' "$OUT/demo.gif" "$OUT/demo.mp4"
