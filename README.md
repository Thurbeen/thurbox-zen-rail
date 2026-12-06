# zen-rail

A thurbox interface mod. It gives the agent pane almost the full width.

![F9 swaps the session list for a rail of status dots, alt+j jumps to the session that needs you, and the peek card shows another session](https://github.com/Thurbeen/thurbox-zen-rail/releases/download/v0.1.0/demo.gif)

[Watch the demo as a video](https://github.com/Thurbeen/thurbox-zen-rail/releases/download/v0.1.0/demo.mp4).

## What it draws

- `F9`, the key that hides the session list, now puts a rail of 5
  columns in its place, on the left edge of the agent pane. The agent's
  terminal gets all the other columns, and its program sees the new width.
  The rail shows one row per session, in the list's order, on a tinted
  column. Each row holds the session's status glyph and colour, the same
  ones the session list shows, from the same source: a working session
  spins, a blocked one is a diamond, an unreported one is `?`. The
  selected session's row has a bar and the selection colour. A blocked
  session's row is tinted and pulses. Press `F9` again to get the session
  list back. If you rebind the list's toggle, the rail follows the new key.
- The rail takes the mouse. Point at a row: the row lights up, and the
  agent pane's bottom border names the session, its status and how long
  it has had it. Click a row to open that session in the agent pane; a
  blocked session's row jumps to it the same way. Click the row of the
  session you are on to open its peek card. A click outside the card
  closes it.
- While the peek card is open, thurbox gives it every key. The card uses
  `j`, `k`, `down`, `up`, `enter`, `n` and `esc`; any other key closes the
  card, so press that key again for what it does.
- The `zen rail: peek` command, in thurbox's `Ctrl+P` palette, opens a
  peek card beside that session's dot. The card shows another session:
  its agent and how long it has had its status, its repository and
  branch, its model, cost and context use when the agent reports them,
  its last activity, and a sparkline of its recent CPU use. `j`/`k` show
  the next or previous session. `enter` goes to that session. `n` goes to
  the next session that needs you. `esc` closes the card.
- `alt+j` goes to the next session that needs you: blocked, done,
  failed or unreachable. When no session needs you, `alt+j` goes back to
  the session you came from.
- While the rail is open, a session that becomes blocked, done or failed
  raises a toast on the agent pane's bottom border. The toast names the
  session and the jump key, and a bar shows how long it stays (12
  seconds). Two toasts stack side by side. Jumping to a session dismisses
  its toast.

Nothing changes until you hide the list. The session list keeps its
usual width while the rail is closed.

## Install and remove

```bash
thurbox-cli mod install git+https://github.com/Thurbeen/thurbox-zen-rail
thurbox-cli mod remove git+https://github.com/Thurbeen/thurbox-zen-rail
```

It needs thurbox 3.38.0 or later. The install clones this repository to
`thurbox-zen-rail/` in your interface directory, and the pane requires its
modules from there.

The mod places itself. You do not edit `layout.lua`, and the mod works
with a `layout.lua` that you edited. If you remove the mod while the rail
is open, the list stays hidden and the agent keeps the full width, as `F9`
does without the mod. Press `F9` to get the list back.

## Keys

| Key | Where | Action | Does |
| --- | --- | --- | --- |
| `F9` | everywhere | `sessions.toggle_panel` | Hides the session list and shows the rail, or shows the list again. It is thurbox's own key. |
| `alt+j` | everywhere | `zen_rail.jump` | Goes to the next session that needs you, or back when none does. |
| none | `Ctrl+P` palette | `zen_rail.peek` | Opens or closes the peek card. |
| `j`/`k`, `down`/`up` | peek card | | Shows the next or previous session. |
| `enter` | peek card | | Goes to the session on the card. |
| `n` | peek card | | Goes to the next session that needs you. |
| `esc` | peek card | | Closes the card. |
| click | rail row | `zen_rail.pick` | Opens that session, or peeks at it when it is already open. |

`alt+j` is global: it is taken before the agent's terminal sees it, so
the agent's shell loses that chord. You can rebind it with `bindings` in
`ui.json`, and you can give `zen_rail.peek` a key the same way. Both
actions are in thurbox's `Ctrl+P` palette, which lists them with their
keys. The
action band shows a `Jump` pill for `alt+j`. The rail has no key of its
own: it is how the hidden list looks while the mod is installed.

A click on a row runs `zen_rail.pick`, and the row it names is the one
under the pointer, which thurbox publishes as `thurbox.hover`. A terminal
reports the pointer's moves to thurbox, so that row is the one you
clicked. A terminal that sends a click with no move before it can make
the click open the row the pointer was last on.

## Requirements and conflicts

- thurbox 3.38.0 or later. The gate runs on 3.38.0.
- No dependency besides thurbox: the mod is Lua in the mod sandbox.
- Linux is tested. macOS runs the same Lua, but no test runs there yet.
- It decorates the `center` slot. Another mod that decorates `center`
  runs too, in load order.
- It shows the rail whenever the session list is hidden, so a mod that
  hides the list for its own reasons also shows the rail.

## Capabilities

This mod declares no capability. It runs no program (`run`, `program`),
reads no file (`files`), and does not type into or create a session
(`sessions`). It reads the session list that thurbox publishes to every
pane.

## Files

| File | Is |
| --- | --- |
| `mods/56_zen_rail.lua` | The pane. It decorates the `center` slot with the rail and the toasts, and it is the float that draws the peek card. |
| `lib/rail.lua` | The rail and the toasts beside and on the agent pane. |
| `lib/peek.lua` | The peek card and its keys. |
| `lib/zen.lua` | Session lookup, the jump order, toasts, and the CPU history. |
| `mod.toml` | The manifest: the pane to load, and the thurbox it needs. |

The rail hides the session list with `panels.hide("sessions")`, which
every release has. The rail is part of the agent pane's tree, so the
terminal beside it is sized to the columns that are left.

## Colours

The mod names theme roles only. The rail's fill, the blocked row's tint and
the toasts' background blend a role into the theme's background, which
needs a theme with `#rrggbb` colours, such as `doom` or `catppuccin-mocha`.
On a theme of terminal colours, such as `default`, those three draw without
a background.

## Cost

One decorator runs each time the agent pane draws. While the rail is
closed, it returns the tree unchanged, but the kernel still copies that
tree to Lua and back once per draw. The float renders an empty node while
the peek card is closed.

## Development

`demo/record.sh <dir>` records `demo.gif` and `demo.mp4` from the
installed thurbox, with `agg` and `ffmpeg`. They are release assets, not
files in this repository.

`scripts/check.sh` is the gate, and CI runs it on thurbox 3.38.0. It
checks the Lua with `stylua` and `selene` (`thurbox.yml` is the mod
sandbox's standard library, copied from thurbox 3.38.0), checks the shell
with `shellcheck`, and runs `tests/e2e.sh`.

The end-to-end test starts the installed `thurbox` in a private tmux
server, with a sandboxed Fleet and one stand-in agent session. It installs
this repository's `HEAD` with `mod install git+file://…`, so commit first.
Then it checks:

- `mod check` loads the mod.
- The agent's terminal reports 88 of 120 columns with the list shown, 113
  with the rail, and 88 again after `F9` brings the list back.
- For each of six sessions in different states, the rail's glyph is the
  glyph the session list shows, and the rail column holds no letters.
- Hovering a row labels it, and each click opens the right session; a
  second click peeks, and a key the card does not use closes it.
- `alt+j` goes back, and the `Ctrl+P` palette offers the peek and opens it.
- `mod remove` unloads the mod.

## License

MIT
