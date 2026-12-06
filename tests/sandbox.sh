#!/usr/bin/env bash

export LC_ALL=C.UTF-8

first_cols() {
  sed -E "s/^(.{0,$1}).*/\\1/"
}

sandbox_init() {
  S=$(mktemp -d)
  SOCK="zen-rail-$$"
  export HOME="$S/home" XDG_CONFIG_HOME="$S/config" XDG_DATA_HOME="$S/data"
  export XDG_STATE_HOME="$S/state" XDG_CACHE_HOME="$S/cache" TMUX_TMPDIR="$S/tmux"
  export RUNTIME_MUX_CONFIG="$S/runtime-mux.toml"
  unset FLEET_CONFIG THURBOX_CONFIG_DIR THURBOX_DATA_DIR THURBOX_UI_DIR THURBOX_SOCKET TMUX
  mkdir -p "$HOME/.local/bin" "$HOME/agents" "$HOME/code" "$XDG_CONFIG_HOME" \
    "$XDG_DATA_HOME" "$XDG_STATE_HOME" "$XDG_CACHE_HOME" "$TMUX_TMPDIR"
  printf "[workspace]\nroot = '%s'\n" "$S/workspaces" >"$RUNTIME_MUX_CONFIG"
  mkdir -p "$XDG_CONFIG_HOME/thurbox"
  printf '[features]\nversion_check = false\nauto_update = false\n' >"$XDG_CONFIG_HOME/thurbox/settings.toml"

  cat >"$HOME/.local/bin/claude" <<'AGENT'
#!/bin/sh
behaviour="$HOME/agents/$(basename "$PWD").sh"
if [ -f "$behaviour" ]; then . "$behaviour"; else fleet signal working '{}'; fi
exec sh
AGENT
  chmod +x "$HOME/.local/bin/claude"
  export PATH="$HOME/.local/bin:$PATH"

  fleet init >/dev/null
  nohup fleet up >"$S/fleet-up.log" 2>&1 </dev/null &
  echo "$!" >"$S/fleet-up.pid"
  sleep 2
}

sandbox_teardown() {
  tmux -L "$SOCK" kill-server >/dev/null 2>&1 || true
  if [ -f "$S/fleet-up.pid" ]; then kill "$(cat "$S/fleet-up.pid")" 2>/dev/null || true; fi
  tmux -L runtime-mux kill-server >/dev/null 2>&1 || true
  for _ in 1 2 3 4 5; do
    rm -rf "$S" 2>/dev/null && return 0
    sleep 1
  done
  rm -rf "$S"
}

add_session() {
  local name="$1" dir="$HOME/code/$1"
  mkdir -p "$dir"
  if [ -n "${2:-}" ]; then printf '%s\n' "$2" >"$HOME/agents/$name.sh"; fi
  git init -q -b main "$dir"
  printf '# %s\n' "$name" >"$dir/README.md"
  git -C "$dir" add -A
  git -C "$dir" -c user.email=e2e@example.invalid -c user.name=e2e commit -q -m init
  printf '{"apiVersion":"fleet/v1alpha1","kind":"Task","metadata":{"name":"%s"},"spec":{"harness":"claude-code","host":"local","dispatch":true,"workspace":["file://%s"]}}' \
    "$name" "$dir" | fleet apply -f - >/dev/null
}

start_thurbox() {
  printf 'set -g status off\nset -g escape-time 0\nset -g default-terminal tmux-256color\nset -ga terminal-overrides ",*:Tc"\n' >"$S/tmux.conf"
  tmux -L "$SOCK" -f "$S/tmux.conf" new-session -d -s zen -x "$1" -y "$2" thurbox
  wait_for "Sessions" "thurbox did not start"
}

keys() { tmux -L "$SOCK" send-keys -t zen "$@"; }

screen() { tmux -L "$SOCK" capture-pane -p -t zen; }

fail() {
  printf 'FAIL: %s\n' "$1" >&2
  screen >&2 || true
  exit 1
}

wait_for() {
  local wanted="$1" what="$2"
  for _ in $(seq 1 100); do
    if grep -qF -- "$wanted" <<<"$(screen)"; then return 0; fi
    sleep 0.2
  done
  fail "$what"
}

wait_gone() {
  local gone="$1" what="$2"
  for _ in $(seq 1 50); do
    if ! grep -qF -- "$gone" <<<"$(screen)"; then return 0; fi
    sleep 0.2
  done
  fail "$what"
}

install_mod() {
  thurbox-cli mod install "git+file://$1" >"$S/install.txt" 2>&1 || {
    cat "$S/install.txt" >&2
    fail "mod install"
  }
  thurbox-cli mod check >"$S/check.txt" 2>&1 || {
    cat "$S/check.txt" >&2
    fail "mod check"
  }
  grep -q 'zen-rail' "$S/check.txt" || fail "mod check does not list zen-rail"
  wait_for "Jump" "the Jump pill did not appear"
}

focus_session() {
  thurbox-cli ui action session.focus --session "$1" >"$S/focus.txt" 2>&1 || {
    cat "$S/focus.txt" >&2
    fail "focus the $1 session"
  }
  wait_for "$1 (claude-code)" "the agent pane did not show $1"
  wait_for "$ " "the agent's shell did not prompt"
}

rail_row_named() {
  local row
  for row in $(screen | first_cols 5 | grep -n '[^ ▌▏]' | cut -d: -f1 | awk -v last="$(screen | wc -l)" '$1 > 2 && $1 < last'); do
    point_at "$row"
    if grep 'click:' <<<"$(screen)" | grep -F " $1 · " >/dev/null; then
      printf '%s' "$row"
      return 0
    fi
  done
  fail "no rail row is $1"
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
