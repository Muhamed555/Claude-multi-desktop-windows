# claude-multi-desktop for Windows

**Run several Claude Desktop accounts at the same time on one Windows PC.** Each window has its own sign-in and chats; all of them share one Claude Code setup (`%USERPROFILE%\.claude`), so a session in one account can send work to a session in another.

A Windows port of [jackson-cmd/claude-multi-desktop](https://github.com/jackson-cmd/claude-multi-desktop) (macOS, MIT). Same commands, same behaviour, rewritten in PowerShell. One script, no dependencies, works with the Windows PowerShell that ships with Windows (5.1) and with PowerShell 7. It never modifies Claude Desktop.

[![tests](https://github.com/Muhamed555/claude-multi-desktop-windows/actions/workflows/windows.yml/badge.svg)](https://github.com/Muhamed555/claude-multi-desktop-windows/actions/workflows/windows.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
![Windows 10 and 11](https://img.shields.io/badge/platform-Windows%2010%20%7C%2011-lightgrey.svg)

> **Unofficial, for legitimate use only.** Built for one person with, say, a personal and a work Claude account. Do not use it to get around usage limits or to share accounts. Not affiliated with Anthropic.

![Two Claude Desktop accounts open side by side](screenshots/02-two-accounts-side-by-side.png)

## Quick start

You need Windows 10 or 11 and [Claude Desktop](https://claude.ai/download).

```powershell
git clone https://github.com/Muhamed555/claude-multi-desktop-windows
cd claude-multi-desktop-windows
powershell -ExecutionPolicy Bypass -File .\install.ps1   # copies it to %LOCALAPPDATA%\Programs and adds it to your PATH
```

No git? On the GitHub page click **Code → Download ZIP**, extract it, open PowerShell in the extracted folder and run the last line above.

Open a new terminal, then:

```powershell
claude-multi-desktop add Work              # a Start menu launcher "Claude Work" with its own sign-in
claude-multi-desktop open Work             # opens a second Claude window; sign in with your other account
claude-multi-desktop add Main --default    # a launcher for the account you already use
```

**Claude Work** and **Claude Main** are now in your Start menu. Pin them to the taskbar or Start and click whichever account you want; both stay open side by side.

`-ExecutionPolicy Bypass` applies to that one run only; it changes no setting. The installed `claude-multi-desktop` command is a `.cmd` file and is not affected by the policy. To uninstall: `powershell -ExecutionPolicy Bypass -File .\install.ps1 -Uninstall` (your launchers and account folders are kept).

## Commands

```text
claude-multi-desktop add NAME [--icon ICON] [--color HEX]   a launcher with its own sign-in
claude-multi-desktop add NAME --default                     a launcher for the account you already use
claude-multi-desktop icon NAME [--icon ICON] [--color HEX]  a new icon or colour
claude-multi-desktop rename NAME NEW                        rename; sign-in and chats stay
claude-multi-desktop list                                   your launchers and which are open
claude-multi-desktop open NAME                              open that account's window
claude-multi-desktop quit NAME... | --all [--force]         quit (do this before you update Claude Desktop)
claude-multi-desktop doctor [--fix]                         check and repair launchers
claude-multi-desktop peers                                  Claude Code sessions running in every account
claude-multi-desktop remove NAME [--delete-data]
```

`ICON` is `letter` (a coloured square with the first letter, the default), `claude` (your own Claude icon with a coloured letter badge, drawn from the claude.exe on your PC) or the path of any picture (PNG, JPEG, BMP, GIF, ICO).

![The icons the tool draws](screenshots/04-icons.png)

## How it works

| | macOS original | This Windows port |
|---|---|---|
| Launcher | `~/Applications/Claude NAME.app` | `Start Menu\Programs\Claude NAME.lnk` (set `CMD_APPS_DIR` to change) |
| What it runs | `open -n -a Claude.app --args --user-data-dir=…` | `claude.exe --user-data-dir="%APPDATA%\Claude-NAME"` |
| Sign-in and chats | `~/Library/Application Support/Claude-NAME` | `%APPDATA%\Claude-NAME` |
| Icon | `.icns` drawn with AppKit | `.ico` drawn with System.Drawing, in `%LOCALAPPDATA%\claude-multi-desktop\icons` |
| Quit | SIGTERM (as Cmd-Q) | `taskkill` without `/F` (as clicking X), then ends what is left in the tray; `--force` ends a window that stays open |
| Shared Claude Code setup | `~/.claude` | `%USERPROFILE%\.claude` |

Every launcher is an ordinary shortcut to the claude.exe you already have, using Electron's public `--user-data-dir` flag. Nothing is copied or patched and nothing runs in the background; when Claude updates, every account gets the update. The shortcut itself is the only record: its Description field holds the icon style and colour.

Claude Desktop is looked for in `%LOCALAPPDATA%\AnthropicClaude`, `%LOCALAPPDATA%\Programs\Claude` and `%ProgramFiles%\Claude`; set `CLAUDE_APP=C:\path\to\claude.exe` if yours is elsewhere. Only claude.exe files inside the Claude Desktop folder count as open accounts, so the Claude Code CLI (also called `claude.exe`) is never mistaken for one.

## Sessions talk across accounts

Claude Code in every account reads the same `%USERPROFILE%\.claude`, so skills, `CLAUDE.md`, memory and MCP servers are shared, and sessions in different accounts can message each other with Claude Code's `ListAgents` and `SendMessage` tools. `claude-multi-desktop peers` shows which session runs in which account. The `account-handoff` Claude Code plugin in `plugins/` does such hand-overs carefully (it refuses to move work because an account hit a usage limit). Install it in Claude Code with:

```text
/plugin marketplace add Muhamed555/claude-multi-desktop-windows
/plugin install account-handoff@multi-desktop-windows
```

## Screenshots

These are taken on a real Windows machine with the real Claude Desktop: run the `windows` workflow by hand (**Actions → windows → Run workflow**) and its `screenshots` job runs `tests\screenshots.ps1` and commits fresh ones. The log of that run is [`screenshots/ci-log.txt`](screenshots/ci-log.txt).

| Launchers in the Start menu | `list` and `quit --all` in a terminal |
|---|---|
| ![Launchers](screenshots/01-launchers-in-start-menu.png) | ![Terminal](screenshots/03-terminal-list-and-quit.png) |

## Tests

`tests\test.ps1` ports every test of the original (add, refusals, icons, rename, doctor, quit, remove, peers) plus Windows ones (the `.cmd` shim, `--force`, the Claude Code CLI not counting as an account). It runs in a throwaway APPDATA with a stand-in claude.exe and never opens Claude:

```powershell
powershell -ExecutionPolicy Bypass -File tests\test.ps1
```

CI runs it with the tool on both Windows PowerShell 5.1 and PowerShell 7.

## Known limits

- **One taskbar group.** All accounts run the same claude.exe, which sets its own taskbar ID, so Windows groups their windows under one taskbar button (visible in the side-by-side screenshot). Each launcher still has its own icon in Start and when pinned.
- **Claude goes to the tray when its window closes** and keeps running. `quit` closes the window first (so Claude can save its state), then ends what is left in the tray. It stops and reports instead only when a window stays on screen, which may be a question for you; `--force` ends that too.
- **The `claude` icon style looks soft.** On the Claude Desktop build tested (6.28899.6) only a 32 px icon could be read from claude.exe, so the badge icon is scaled up. The `letter` and picture styles are sharp.
- Not ported from the Mac version: Homebrew/npm/PyPI packages, the `.pkg`/`.dmg` installers and the double-click manager app. `install.ps1` replaces them.

## License

MIT, like the original. See [LICENSE](LICENSE).
