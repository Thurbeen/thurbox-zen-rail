# zen-rail

A [thurbox](https://github.com/Thurbeen/thurbox) interface mod. When you hide
the session list, it puts a 5-column rail of status dots in its place, so the
agent pane gets almost the full width.

![F9 swaps the session list for a rail of status dots, alt+j jumps to the session that needs you, and the peek card shows another session](https://github.com/Thurbeen/thurbox-zen-rail/releases/download/v0.1.0/demo.gif)

`demo/record.sh` records the demo.
[Watch it as a video](https://github.com/Thurbeen/thurbox-zen-rail/releases/download/v0.1.0/demo.mp4).

## Install

```sh
thurbox-cli mod install git+https://github.com/Thurbeen/thurbox-zen-rail
thurbox-cli mod check
```

The mod places itself: you do not edit `layout.lua`.
`thurbox-cli mod update` fetches a newer version.

## Keys and palette actions

| Key | Where | Does |
| --- | --- | --- |
| `F9` | everywhere | Thurbox's own key: hides the session list and shows the rail, or brings the list back. |
| `alt+j` | everywhere | Goes to the next session that needs you (blocked, done, failed or unreachable), or back to the one you came from when none does. |
| `j` / `down`, `k` / `up` | peek card | Shows the next or previous session. |
| `enter` | peek card | Goes to the session on the card. |
| `n` | peek card | Does what `alt+j` does. |
| any other key | peek card | Closes the card. Press the key again for its usual action. |

The rail follows the session list's toggle, so it moves with `F9` if you
rebind it. `alt+j` is global: the agent's terminal never sees that chord.
Rebind it with `bindings` in `ui.json`. The action band shows it as a
`Jump` pill.

The `Ctrl+P` palette has two actions, which you can also bind in `ui.json`:

| Action | Palette entry |
| --- | --- |
| `zen_rail.peek` | `zen rail: peek at another session without leaving yours` |
| `zen_rail.jump` | `zen rail: jump to the next session that needs you, or back when none does` |

The peek card shows another session: its agent and how long it has had its
status, its repository and branch, its model, cost and context use when the
agent reports them, its last activity, and a sparkline of its recent CPU use.

Mouse on the rail:

- Point at a row: the agent pane's bottom border shows that session's name,
  status and how long it has had it.
- Click a row to open that session. Click the row of the session you are on
  to open or close its peek card. A click outside the card closes it.

While the rail is open, a session that turns blocked, done or failed raises
a toast on the agent pane's bottom border for 12 seconds. At most two show.
Going to the session dismisses its toast.

## Settings

None.

## Remove

```sh
thurbox-cli mod remove git+https://github.com/Thurbeen/thurbox-zen-rail
```

`mod remove` takes the source you installed from, not the `zen-rail` name.

If the rail is open when you remove the mod, the session list stays hidden.
Press `F9` to bring it back.

## Requirements

- thurbox 3.38.0 or later.
- No capability: the mod runs no program, reads no file and does not touch
  sessions. It reads the session list thurbox publishes to every pane.
- Linux and macOS. Only Linux is tested.
- No other program.

## Limits

- It decorates the `center` slot. Another mod that decorates `center` runs
  too, in load order.
- It shows the rail whenever the session list is hidden, including when
  another mod hides it.
- The rail's fill, the blocked row's tint and the toasts' background need a
  theme with `#rrggbb` colours, such as `doom` or `catppuccin-mocha`. On a
  theme of terminal colours, such as `default`, they draw without a
  background.
- A click opens the row under the last reported pointer position. A
  terminal that sends a click without a move before it can open the wrong
  row.

## Develop

- `scripts/check.sh` is the gate CI runs on thurbox 3.38.0: `stylua`,
  `selene`, `shellcheck` and `tests/e2e.sh`. Commit first: the end-to-end
  test installs this repository's `HEAD`.
- `demo/record.sh <dir>` records `demo.gif` and `demo.mp4` with `agg` and
  `ffmpeg`.

## License

MIT
