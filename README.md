# Claude Widgets for KDE Plasma

Two KDE Plasma 6 panel widgets that show what [Claude Code](https://claude.com/claude-code) is doing:

- **Claude Status**: a pixel-art crab for every open Claude Code session, plus a one-line status in your taskbar.
- **Claude Usage**: two bars showing how much of your 5-hour and weekly Claude usage you've used, with an estimate of when each will run out.

## Claude Status

The taskbar shows one crab for each Claude Code session you have open. Each crab animates to show what its session is doing:

| State | Text | Crab |
|---|---|---|
| Working | A random silly verb, plus what it's doing (e.g. `Bribing the compiler · Editing main.py`) | Busy claws |
| Running tests | `Running tests…` | Busy claws |
| Needs you | `⚠ Needs your permission` / `Has a question for you` / … | Waves its claws; the widget flags itself for attention and sends a desktop notification |
| Finished | `Done ✓` | A little victory hop |
| Idle | `Idle` | Blinks and bobs |

Extras:

- **Rare gags.** Every 25–75 seconds a crab that isn't busy does something silly: a dance, a nap, digging into the sand, a sideways scuttle, or snapping its claws.
- **Death.** When you close a terminal (or `/exit`), its crab flips belly-up, twitches, splats into a puddle, gives up a little ghost, and ends on a tombstone before disappearing.
- **Popup.** Click the widget for a list of every session with its project, status, how long it has been in that state, and its folder.

The text describes the session that needs you most (or the most recently active one); `(+N)` means N more sessions are open.

## Claude Usage

```
5h ████████░░ 1h40m
7d ███░░░░░░░ ok
```

- **Bars:** green below 80%, amber from 80 to 90%, red from 90%.
- **Number after each bar:** the estimated time until that limit runs out, based on how fast your usage has been climbing (the last 30 minutes for 5h, the last 24 hours for 7d). Otherwise:
  - `ok`: it will reset before you run out
  - `—`: usage isn't climbing
  - `full`: you're at 100%
- **Popup:** click for exact percentages, reset times, and when the numbers last updated.
- **Faded bars:** no Claude Code window has reported for 10 minutes, so the numbers may be out of date.

Usage numbers come from Claude Code itself, so they need a Claude.ai subscription, and they only update while a Claude Code window is open and responding.

## Requirements

- KDE Plasma 6 (`kpackagetool6`)
- Claude Code
- `jq` and `flock` (`flock` is in `util-linux`, which most distros ship by default)
- Optional: `notify-send` (`libnotify`) for desktop notifications

On Debian/Ubuntu/Kubuntu:

```bash
sudo apt install jq util-linux libnotify-bin
```

On Fedora: `sudo dnf install jq util-linux libnotify`. On Arch: `sudo pacman -S jq util-linux libnotify`.

## Install

```bash
git clone https://github.com/Oli-thorn/claude-plasma-widgets.git claude-widgets
cd claude-widgets
./install.sh
```

Then:

1. **Restart Claude Code sessions** that are already open, so they pick up the new hooks.
2. **Add the widgets:** right-click your panel → *Add or Manage Widgets…* → search for **Claude Status** and **Claude Usage**.
3. If they don't show up, or after updating, restart the panel:
   ```bash
   plasmashell --replace &
   ```

`install.sh` does three things:

- Copies the two hook scripts to `~/.local/share/claude-widget/`.
- Adds hooks to `~/.claude/settings.json`, and sets the status line if you don't already have one. It backs the file up first to `~/.claude/settings.json.bak-claude-widget` and leaves your other settings alone.
- Installs both widgets with `kpackagetool6`.

> **Already have a Claude Code status line?** The installer won't replace it, which means the Usage widget gets no data. To fix that, have your own status line script also pipe its input to `~/.local/share/claude-widget/claude-usage-statusline.sh`.

### Updating

Pull the latest changes, run `./install.sh` again, then `plasmashell --replace &`.

### Uninstall

```bash
./install.sh --uninstall
```

This removes the hooks and status line it added (and only those), both widgets, and the files under `~/.local/share/claude-widget` and `~/.cache/claude-widget`.

## Settings

Right-click **Claude Status** → *Configure…*:

| Setting | Default |
|---|---|
| Text width (px, 0 = fit text) | 260 |
| Crab size (% of panel height) | 90 |
| Font size (pt, 0 = theme default) | 0 |
| Show what it's doing (`· Editing main.py`) | on |
| How long to show `Done ✓` (seconds) | 30 |

Environment variables for the hook scripts:

- `CLAUDE_WIDGET_NOTIFY=0`: turn off desktop notifications.
- `CLAUDE_WIDGET_DIR`: where state is written (default `~/.cache/claude-widget`). The widgets always read the default location, so only change this for testing.

## How it works

```
Claude Code ──hooks──────▶ claude-widget-hook.sh ──────▶ ~/.cache/claude-widget/state.json  ──▶ Claude Status
            ──status line─▶ claude-usage-statusline.sh ─▶ ~/.cache/claude-widget/usage.jsonl ──▶ Claude Usage
```

- **Status:** Claude Code runs [hooks](https://docs.claude.com/en/docs/claude-code/hooks) on events like starting a tool, finishing a turn, or needing permission. The hook script records each session's state in a JSON file, which the widget reads every 0.7 seconds. Sessions whose `claude` process has gone are dropped, which is what triggers the death animation.
- **Usage:** Claude Code passes your current rate-limit numbers to its status line command. The script saves them (only when they change) and prints nothing, so your status line stays blank. The widget reads the history every 30 seconds and works out the estimates.

Neither script makes network requests or reads your login, and both are written so they can never break or slow down Claude Code: they always exit successfully and print nothing.

## Project layout

```
hooks/claude-widget-hook.sh         Claude Code hook → session state
hooks/claude-usage-statusline.sh    Claude Code status line → usage history
plasmoid/                           Claude Status widget (crab sprites in contents/ui/sprite.js)
usage-plasmoid/                     Claude Usage widget (estimates in contents/ui/usage.js)
install.sh                          install / update / --uninstall
```

Run the usage estimate self-check with `node usage-plasmoid/test-usage.js`.

## Troubleshooting

- **Widget says "No Claude session".** Restart your Claude Code sessions after installing, and check that `~/.cache/claude-widget/state.json` appears once you send Claude a message.
- **Usage bars stay empty.** Send Claude Code a message, then check whether `~/.cache/claude-widget/usage.last` exists. If it doesn't, check that `statusLine` in `~/.claude/settings.json` points at `claude-usage-statusline.sh`, and that you're on a Claude.ai subscription.
- **Changes don't show up after updating.** Run `plasmashell --replace &`. Plasma doesn't reload a widget that's already on the panel.
- **A session is stuck on "Running tests".** It updates with Claude's next action. Background test runs keep showing it until Claude is woken by the tests finishing.

## License

MIT
