#!/usr/bin/env bash
set -euo pipefail

REPO=$(cd "$(dirname "$0")/.." && pwd)
COLS=120
ROWS=30
LIST_COLS=30
RAIL_COLS=5
BORDERS=2

# shellcheck source=tests/sandbox.sh
. "$REPO/tests/sandbox.sh"
sandbox_init
trap sandbox_teardown EXIT

agent_cols() {
  local tag="$1"
  for _ in 1 2 3 4 5; do
    keys -l "clear; echo $tag=\$(tput cols)"
    keys Enter
    for _ in $(seq 1 15); do
      if screen | grep -q "$tag=[0-9]"; then
        screen | grep -o "$tag=[0-9]*" | tail -n 1 | cut -d= -f2
        return 0
      fi
      sleep 0.2
    done
  done
  fail "the agent's shell did not answer $tag"
}

list_glyph() {
  screen | first_cols $((LIST_COLS - 1)) | grep -v '╌' |
    awk -v name="$1" '{ for (i = 2; i <= NF; i++) if ($i == name) { print $(i - 1); exit } }'
}

spinner_frame() {
  case "$1" in
    ⠋ | ⠙ | ⠹ | ⠸ | ⠼ | ⠴ | ⠦ | ⠧ | ⠇ | ⠏) return 0 ;;
    *) return 1 ;;
  esac
}

same_glyph() {
  [ "$1" = "$2" ] || { spinner_frame "$1" && spinner_frame "$2"; }
}

rail_rows() {
  screen | first_cols 5 | grep -n '[^ ▌▏]' | cut -d: -f1 | awk -v last="$ROWS" '$1 > 2 && $1 < last'
}

hovered_name() {
  screen | grep 'click:' | tail -n 1 | awk '{ for (i = 1; i < NF; i++) if ($(i + 1) == "·") { print $i; exit } }'
}

expect_cols() {
  local tag="$1" wanted="$2" got="" attempt
  for attempt in 1 2 3 4 5 6 7 8 9 10; do
    got=$(agent_cols "$tag$attempt")
    if [ "$got" = "$wanted" ]; then
      printf 'ok: %s, the agent has %s columns\n' "$tag" "$got"
      return 0
    fi
    sleep 0.3
  done
  fail "$tag: the agent's terminal is $got columns wide, not $wanted"
}

add_session demo
add_session other
add_session stuck "fleet signal blocked '{}'"
add_session resting "fleet signal idle '{}'"
add_session asking "fleet signal prompt '{}'"
add_session silent ":"
start_thurbox "$COLS" "$ROWS"
wait_for "demo" "the demo session did not appear"
wait_for "other" "the other session did not appear"
install_mod "$REPO"
printf 'ok: installed from git+file and loaded\n'

focus_session demo
expect_cols list $((COLS - LIST_COLS - BORDERS))

NAMES="demo other stuck resting asking silent"
list_glyphs() {
  local name glyph
  for name in $NAMES; do
    glyph=$(list_glyph "$name")
    if spinner_frame "$glyph"; then glyph=spinner; fi
    printf '%s=%s ' "$name" "$glyph"
  done
}

for name in $NAMES; do wait_for " $name " "the list does not show $name"; done
settled=""
for _ in $(seq 1 30); do
  first=$(list_glyphs)
  sleep 1.5
  if [ "$first" = "$(list_glyphs)" ] && [ "$first" = "${settled:-}" ]; then break; fi
  settled=$first
done
declare -A in_list
for name in $NAMES; do
  in_list[$name]=$(list_glyph "$name")
  [ -n "${in_list[$name]}" ] || fail "no glyph before $name in the list"
done
printf 'ok: the list settled: %s\n' "$(list_glyphs)"

keys F9
wait_for "  ≡  " "F9 did not open the rail"
expect_cols rail $((COLS - RAIL_COLS - BORDERS))

if screen | sed -n "3,$((ROWS - 1))p" | first_cols 5 | grep -q '[[:alpha:]]'; then
  fail "the rail column shows letters"
fi
printf 'ok: the rail column holds no letters\n'

checked=0
for row in $(rail_rows); do
  point_at "$row"
  name=$(hovered_name)
  [ -n "$name" ] || fail "pointing at rail row $row shows no session"
  glyph=$(screen | sed -n "${row}p" | first_cols 5 | sed 's/[ ▌▏]//g')
  same_glyph "$glyph" "${in_list[$name]}" ||
    fail "$name: the rail shows $glyph, the list shows ${in_list[$name]}"
  printf 'ok: %s has the list glyph %s on the rail\n' "$name" "$glyph"
  checked=$((checked + 1))
done
[ "$checked" = 6 ] || fail "the rail compared $checked sessions, not 6"

row=$(rail_row_named other)
point_at "$row"
wait_for "other · " "pointing at the other dot shows no label"
printf 'ok: pointing at a dot labels it\n'
click_on "$row"
wait_for "other (claude-code)" "a click on the other dot did not switch to it"
expect_cols click-other $((COLS - RAIL_COLS - BORDERS))

row=$(rail_row_named demo)
click_on "$row"
wait_for "demo (claude-code)" "a click on the demo dot did not switch to it"
printf 'ok: a click on a dot switches to its session\n'

click_on "$row"
wait_for "esc close" "a second click on the selected dot did not open its peek card"
printf 'ok: a second click peeks\n'
keys F9
wait_gone "esc close" "a key the peek card does not use left the card on screen"
printf 'ok: a key the card does not use closes it\n'

row=$(rail_row_named stuck)
click_on "$row"
wait_for "stuck (claude-code)" "a click on the blocked dot did not jump to it"
expect_cols click-stuck $((COLS - RAIL_COLS - BORDERS))
printf 'ok: a click on a blocked dot jumps to it\n'

keys M-j
wait_for "demo (claude-code)" "alt+j did not go back when no other session needs you"
printf 'ok: alt+j goes back when no other session needs you\n'

keys C-p
wait_for "type to filter commands" "the Ctrl+P palette did not open"
keys -l "peek at another"
wait_for "zen rail: peek" "the Ctrl+P palette does not offer the peek"
keys Enter
wait_for "esc close" "the peek card did not open from the Ctrl+P palette"
keys Escape
for _ in $(seq 1 50); do
  screen | grep -qF "esc close" || break
  sleep 0.2
done
if screen | grep -qF "esc close"; then fail "esc did not close the peek card"; fi
printf 'ok: the peek card opens from the Ctrl+P palette and esc closes it\n'

keys F9
wait_for "Sessions" "F9 did not bring the list back"
expect_cols back $((COLS - LIST_COLS - BORDERS))

thurbox-cli mod remove "git+file://$REPO" >"$S/remove.txt" 2>&1 || {
  cat "$S/remove.txt" >&2
  fail "mod remove"
}
if thurbox-cli mod check 2>&1 | grep -q 'zen-rail'; then fail "zen-rail is still loaded after mod remove"; fi
printf 'ok: removed\n'
printf 'zen-rail e2e: PASS\n'
