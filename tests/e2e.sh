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

rail_row_of() {
  local label="$1" row
  row=$(screen | cut -c1-5 | grep -n -- "$label" | head -n 1 | cut -d: -f1)
  [ -n "$row" ] || fail "the rail shows no dot labelled $label"
  printf '%s' "$row"
}

point_at() {
  keys -l $'\e[<35;3;'"$1"'M'
  sleep 0.3
}

click_on() {
  point_at "$1"
  keys -l $'\e[<0;3;'"$1"'M'
  keys -l $'\e[<0;3;'"$1"'m'
}

expect_cols() {
  local tag="$1" wanted="$2" got
  got=$(agent_cols "$tag")
  [ "$got" = "$wanted" ] || fail "$tag: the agent's terminal is $got columns wide, not $wanted"
  printf 'ok: %s, the agent has %s columns\n' "$tag" "$got"
}

add_session demo
add_session other
add_session stuck "fleet signal blocked '{}'"
start_thurbox "$COLS" "$ROWS"
wait_for "demo" "the demo session did not appear"
wait_for "other" "the other session did not appear"
install_mod "$REPO"
printf 'ok: installed from git+file and loaded\n'

focus_session demo
expect_cols list $((COLS - LIST_COLS - BORDERS))

keys F9
wait_for "  ≡  " "F9 did not open the rail"
expect_cols rail $((COLS - RAIL_COLS - BORDERS))

row=$(rail_row_of " ot")
point_at "$row"
wait_for "other · " "pointing at the other dot shows no label"
printf 'ok: pointing at a dot labels it\n'
click_on "$row"
wait_for "other (claude-code)" "a click on the other dot did not switch to it"
expect_cols click-other $((COLS - RAIL_COLS - BORDERS))

row=$(rail_row_of " de")
click_on "$row"
wait_for "demo (claude-code)" "a click on the demo dot did not switch to it"
printf 'ok: a click on a dot switches to its session\n'

click_on "$row"
wait_for "esc close" "a second click on the selected dot did not open its peek card"
keys Escape
for _ in $(seq 1 50); do
  screen | grep -qF "esc close" || break
  sleep 0.2
done
printf 'ok: a second click peeks\n'

row=$(rail_row_of " st")
click_on "$row"
wait_for "stuck (claude-code)" "a click on the blocked dot did not jump to it"
expect_cols click-stuck $((COLS - RAIL_COLS - BORDERS))
printf 'ok: a click on a blocked dot jumps to it\n'

keys M-j
wait_for "demo (claude-code)" "alt+j did not go back when no other session needs you"
printf 'ok: alt+j goes back when no other session needs you\n'

keys C-p
wait_for "type to filter commands" "the command list did not open"
keys -l "peek at another"
wait_for "zen rail: peek" "the command list does not offer the peek"
keys Enter
wait_for "esc close" "the peek card did not open from the command list"
keys Escape
for _ in $(seq 1 50); do
  screen | grep -qF "esc close" || break
  sleep 0.2
done
if screen | grep -qF "esc close"; then fail "esc did not close the peek card"; fi
printf 'ok: the peek card opens from the command list and esc closes it\n'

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
