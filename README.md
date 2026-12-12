# ghostty-claude-restore

Bring back every Claude Code session after a Mac restart: each one in its own Ghostty tab, in the right folder, mid-conversation.

```
$ cc-restore
Reopened 6 session(s) from Thu Dec 10  9:42 PM.
```

## Why

Claude Code can resume any conversation (`claude --resume`). The hard part after a restart is remembering which conversation was open in which folder, across 6 or 8 tabs. `claude --continue` doesn't help when 2 tabs share a folder, because it only picks the latest one there.

So `cc-save` remembers for you. It runs every 5 minutes in the background and writes down each open session: its folder and its conversation ID. After a restart, 1 command (`cc-restore`) reopens them all.

## What you get

- **Autosave every 5 minutes** while Ghostty is open (a macOS launchd timer, nothing to keep running yourself).
- **1 command to restore.** Every session reopens in its own tab, in 1 new window, by its exact conversation ID.
- **Tab order kept.** A manual `cc-save` reads Ghostty's tab titles to save the order you had.
- **14 days of history.** Each time your set of open sessions changes, the previous set is kept as a dated save, so a set you closed yesterday is still 1 command away.
- **Restore several saves at once** (`cc-restore 2 5`), with each conversation opened only once.
- **No doubles.** Anything already open is skipped.
- **Plain zsh + jq.** No Node, no Python, no Claude Code hooks, and it never edits your Claude Code settings.

## Requirements

- macOS
- [Ghostty](https://ghostty.org) 1.3 or newer (restore uses Ghostty's AppleScript support, added in 1.3)
- [Claude Code](https://claude.com/claude-code), the `claude` command
- `jq` (built into macOS 15 and newer; otherwise `brew install jq`)

Tested with Ghostty 1.3.1, Claude Code 2.1.346 and macOS 26.

## Install

```sh
git clone https://github.com/lbwalton/ghostty-claude-restore.git
cd ghostty-claude-restore
./install.sh
```

This copies `cc-save` and `cc-restore` into `~/.local/bin` and turns on autosave. Options:

- `./install.sh --dry-run` shows what it would do and changes nothing.
- `./install.sh --no-autosave` installs the commands only, if you'd rather save by hand.
- `CC_BIN_DIR=/some/dir ./install.sh` installs the commands somewhere else.

Running it again is safe (it updates the commands and restarts the timer). The first time `cc-save` or `cc-restore` talks to Ghostty, macOS may ask whether your terminal can control Ghostty. Allow it.

## Use

| Command | What it does |
| --- | --- |
| `cc-save` | Save now and show what was saved |
| `cc-save --status` | Is autosave on, when was the last save, how many older saves |
| `cc-restore` | Reopen the latest save |
| `cc-restore --list` | Show the latest save (0) and the dated saves before it (1, 2, ...) |
| `cc-restore 3` | Reopen save 3 from the list |
| `cc-restore 2 5` | Reopen saves 2 and 5 together, each conversation once |
| `--dry-run` | Add to any restore to see what it would open |

Before a planned restart, nothing is needed: autosave has a save from the last 5 minutes. Run `cc-save` by hand if you want the exact tab order too.

```
$ cc-save --status
Autosave:    ON, every 5 min (last run OK)
Last save:   Thu Dec 10  9:42 PM (2 min ago), 6 session(s)
Older saves: 18, back to Thu Nov 26. See them: cc-restore --list

$ cc-restore --list
 0  Thu Dec 10  9:42 PM  6 session(s)
      Fix flaky checkout test
      Pricing page copy
      ...
 1  Thu Dec 10  4:15 PM  5 session(s)
      ...
Reopen one with: cc-restore <n>   (several at once: cc-restore <n> <n> ...)
```

## How it works

1. Claude Code keeps a small file for each running session in `~/.claude/sessions/` (process ID, conversation ID, folder).
2. `cc-save` keeps the sessions whose process is alive and running inside Ghostty, takes each one's title from its conversation file, and writes 1 line per session to `~/.claude/ghostty-restore.tsv`.
3. Before it replaces a save whose set of sessions changed, it copies the old one to `~/.claude/cc-snapshots/<date-time>.tsv`. Copies older than 14 days are deleted, but the newest 30 always stay.
4. `cc-restore` asks Ghostty (via AppleScript) for 1 new window with 1 tab per session, each starting in the session's folder and typing `claude --resume <id>`.

Safety rules: a save with 0 sessions never replaces a good save (so a run right after a restart can't wipe it), and autosave never wakes Ghostty up if it's closed.

To change how long saves are kept, edit `keep_days` and `keep_min` at the top of `bin/cc-save` and run `./install.sh` again. If you set `CLAUDE_CONFIG_DIR`, both commands use it in place of `~/.claude`. To resume with your own flags, set `CC_RESUME_CMD` (default `claude --resume`), for example `CC_RESUME_CMD="claude --model opus --resume" cc-restore`.

## Privacy

Everything stays on your Mac. The saves hold session IDs, folder paths and conversation titles, in `~/.claude`. Nothing is sent anywhere, and the repo's `.gitignore` keeps save files out of git.

## Limits

- **macOS and Ghostty only.**
- **It reads Claude Code's internal files** (the `sessions/` folder and title lines in conversation files). They aren't a public API, so a future Claude Code release could change them. Ghostty calls its AppleScript support a preview in 1.3, so a later Ghostty could change too. If restore breaks after an update, please open an issue.
- **It finds Claude Code by process name** (`claude`). Tested with Claude Code's native install.
- **Sessions come back as tabs in 1 new window.** Splits, window layout and terminal scrollback aren't restored (the conversations are).
- **Autosave is up to 5 minutes behind.** A tab opened or closed in the last 5 minutes before a crash may be missing or come back.

## Uninstall

```sh
./uninstall.sh            # or ./uninstall.sh --dry-run first
```

It stops autosave and removes the 2 commands. Your saves stay in `~/.claude` until you delete them.

## License

MIT. See [LICENSE](LICENSE).
