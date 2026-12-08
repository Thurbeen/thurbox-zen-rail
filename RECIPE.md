# zen-rail

A rail of status dots in place of the hidden session list, a peek card for
another session, and a key that jumps to the session that needs you.

## What you see

When the session list is hidden (`F9`, thurbox's own key), a float that
decorates the `center` slot draws a 5-column rail of status dots where the
list was, and the agent pane takes the rest of the width. A peek card shows
another session over the agent pane. While the rail is open, a session that
turns blocked, done or failed raises a toast on the agent pane's bottom
border for 12 seconds, at most two at a time.

## Interface

- Reads: `thurbox.sessions` (`id`, `name`, `status`, `status_since_ms`,
  `status_source`, `display_order`, `agent`, `repo`, `cwd`, `branch`,
  `notification`, `activity`, `state_why`), `thurbox.metrics.sessions[id]`
  (`cpu_percent`, `agent.model`, `agent.cost_usd`,
  `agent.context_used_percent`), `thurbox.hover`, `thurbox.taken_at_ms`,
  whether the `sessions` panel is shown, the `session.status` event
  (`session`, `name`, `to`), `store.selected`, `thurbox.printing`, and
  `thurbox.registry.keys` for the chord bound to its own key. No setting and
  no file.
- Runs: nothing. It declares no capability.
- Exposes: no setting and no `user.*` event. It writes `store.selected` and
  `store.focus_session` (thurbox's own keys) when it opens a session, and
  keeps its own state in these store keys:
  - `zen_rail.peek`: the id of the session on the peek card, or `nil`.
  - `zen_rail.back`: the session id `alt+j` goes back to.
  - `zen_rail.toasts`: a list of at most 2
    `{ session, body, text, role, glyph, at }`.
  - `zen_rail.rows`: the row spacing, then one session id per line.

  Palette actions `zen_rail.peek` and `zen_rail.jump`, the action
  `zen_rail.pick` (a click on a rail row), a **Jump** pill, and the UI state
  `peek_open` and `rail_open` (booleans).
- Keys: `alt+j` runs `zen_rail.jump` (global): the next session that needs
  you, or back. On the peek card: `j`/`down` and `k`/`up` show the next or
  previous session, `enter` opens it, `n` jumps like `alt+j`, any other key
  closes the card.

## Setup

1. Run `thurbox-cli mod check`.

The mod places itself: no `layout.lua` line, no program, no setting.

## Integration

This mod provides no topic and accepts none. Its `zen_rail.*` store keys
are its own state, not a topic.

## Watch out

- `alt+j` is global, so the agent's terminal never sees that chord. Another
  mod may claim it too; `mod check` names a clash. The user can rebind it
  with `bindings` in `ui.json`.
- The rail shows whenever the session list is hidden, also when something
  else hides it.
- On a theme of terminal colours, such as `default`, the rail and the toasts
  draw without a background. A `#rrggbb` theme such as thurbox's `doom` theme fills them.

## Remove

If the rail is open when the mod is removed, the session list stays hidden.
Press `F9` to bring it back. Nothing else to undo.

## Done when

`thurbox-cli mod check` exits 0, and `F9` replaces the session list with the
rail of status dots.
