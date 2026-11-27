# Claude Multi Desktop for Windows

**Your work and personal Claude accounts, open side by side on one Windows PC: no signing out, no second Windows user, no virtual machine.**

[![tests](https://github.com/Muhamed555/claude-multi-desktop-windows/actions/workflows/windows.yml/badge.svg)](https://github.com/Muhamed555/claude-multi-desktop-windows/actions/workflows/windows.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
![Windows 10 and 11](https://img.shields.io/badge/Windows-10%20%7C%2011-0078D4.svg)
![PowerShell 5.1 and 7](https://img.shields.io/badge/PowerShell-5.1%20%7C%207-5391FE.svg)

![Two Claude Desktop accounts, each signed in separately, open side by side on Windows](screenshots/02-two-accounts-side-by-side.png)

<sub>Two accounts running at once on a real Windows machine, each window at its own sign-in screen. Taken automatically by this repository's CI.</sub>

## The problem

Claude Desktop for Windows holds one sign-in at a time. Start it a second time and the window you already have comes back to the front. If your employer gave you a seat under your work email and you also pay for a personal account, you end up signing out and back in all day.

## What this does

`claude-multi-desktop` adds a Start menu entry per account: **Claude Work**, **Claude Personal**, whatever you name them. Each one opens the Claude Desktop you already installed with its own private data folder, so every account keeps its own sign-in, chats and settings, and all of them can be open at once.

- **No admin rights.** It installs into your user profile only.
- **Nothing patched or copied.** Every entry is a plain Windows shortcut to your existing `claude.exe`. Claude's own updates reach every account.
- **Nothing in the background.** No service, no tray app, no scheduled task.
- **One Claude Code setup for all accounts.** Skills, `CLAUDE.md`, memory and MCP servers in `%USERPROFILE%\.claude` work in every account, and Claude Code sessions in different accounts can hand work to each other.
- **One readable script.** Plain PowerShell that runs on the Windows PowerShell 5.1 built into Windows, or on PowerShell 7.

> **Unofficial.** Not made by or affiliated with Anthropic. It exists so one person can use accounts they are entitled to (typically work and personal) without signing in and out. Do not use it to share accounts or to get around usage limits.

## Install

You need Windows 10 or 11 and [Claude Desktop](https://claude.ai/download), installed the usual way.

**With git:**

```powershell
git clone https://github.com/Muhamed555/claude-multi-desktop-windows
cd claude-multi-desktop-windows
powershell -ExecutionPolicy Bypass -File .\install.ps1
```

**Without git:** on this page click **Code → Download ZIP**, extract it, open PowerShell in the extracted folder (in Explorer: **File → Open Windows PowerShell**, or right-click the folder background → **Open in Terminal**) and run the last line above.

`install.ps1` copies the tool to `%LOCALAPPDATA%\Programs\claude-multi-desktop` and adds it to your user `PATH`. `-ExecutionPolicy Bypass` affects that single run only and changes no system setting. Open a **new** terminal afterwards so it picks up the new `PATH`.

To uninstall, run `powershell -ExecutionPolicy Bypass -File .\install.ps1 -Uninstall`. Your launchers and account data are left alone; remove those first with `claude-multi-desktop remove NAME` if you want them gone too.

## Your first five minutes

```powershell
claude-multi-desktop add Work           # creates "Claude Work" in the Start menu
claude-multi-desktop open Work          # a fresh Claude window opens: sign in with your work account
claude-multi-desktop add Personal --default   # an entry for the account Claude was already signed in to
```

Press <kbd>Win</kbd>, type **Claude Work**, and right-click it → **Pin to taskbar** or **Pin to Start**. From now on you start each account like any other app, in any order, as often as you like.

![The launchers in the Start menu folder, each with its own icon](screenshots/01-launchers-in-start-menu.png)

`--default` matters: it makes a launcher for the sign-in Claude Desktop already has, instead of a new empty one. Without it, every launcher starts signed out.

## Everyday commands

| You want to… | Run |
|---|---|
| Add an account | `claude-multi-desktop add NAME` |
| Add the account Claude already uses | `claude-multi-desktop add NAME --default` |
| Open an account from a terminal | `claude-multi-desktop open NAME` |
| See your accounts and which are running | `claude-multi-desktop list` |
| Close one, several or every account | `claude-multi-desktop quit NAME…` · `quit --all` |
| Change an icon or its colour | `claude-multi-desktop icon NAME --icon claude --color 2E9D6A` |
| Rename an account (sign-in and chats stay) | `claude-multi-desktop rename NAME NEW` |
| Check everything and repair what broke | `claude-multi-desktop doctor` · `doctor --fix` |
| See which Claude Code session runs in which account | `claude-multi-desktop peers` |
| Remove a launcher, keep its data | `claude-multi-desktop remove NAME` |
| Remove a launcher and delete its sign-in and chats | `claude-multi-desktop remove NAME --delete-data` |

Names can have spaces (`add "Client A"`); quote them. `claude-multi-desktop help` prints the full reference.

![quit --all closing two open accounts in Windows Terminal](screenshots/03-terminal-list-and-quit.png)

## Icons

Every launcher gets an icon so you can tell accounts apart in Start and on the taskbar:

| Style | Looks like | How |
|---|---|---|
| `letter` (default) | a rounded square in a colour, with the name's first letter | `add Work` or `--icon letter` |
| `claude` | your own Claude icon with a coloured letter badge, drawn from the claude.exe on your PC | `--icon claude` |
| your picture | any PNG, JPEG, BMP, GIF or ICO | `--icon C:\path\to\picture.png` |

Pick a colour with `--color` and a hex code such as `D2504B`; otherwise each name gets a steady colour of its own.

![The three icon styles: Claude with an M badge, a green P, Claude with a W badge](screenshots/04-icons.png)

If a pinned taskbar icon still shows the old picture after you change it, unpin it and pin it again.

## Where everything lives

| What | Where |
|---|---|
| Launchers | `%APPDATA%\Microsoft\Windows\Start Menu\Programs\Claude NAME.lnk` |
| An account's sign-in, chats and settings | `%APPDATA%\Claude-NAME` |
| The account Claude used before you installed this | `%APPDATA%\Claude` (untouched) |
| Drawn icons | `%LOCALAPPDATA%\claude-multi-desktop\icons` |
| The tool itself | `%LOCALAPPDATA%\Programs\claude-multi-desktop` |
| Claude Code setup shared by every account | `%USERPROFILE%\.claude` |

A launcher is the only record this tool keeps: the shortcut points at `claude.exe --user-data-dir="%APPDATA%\Claude-NAME"`, and its comment field stores the icon style and colour. Deleting a launcher never deletes the account folder, so `add NAME` with the same name brings an account back, still signed in.

## How it behaves on Windows

- **Claude goes to the tray when you close its window**, and keeps running there. `quit` handles this: it asks each window to close, so Claude saves its state, and after a few seconds ends whatever is only left in the tray. If a window stays on screen (Claude may be asking you something), `quit` stops and tells you; answer it, or add `--force`.
- **Quit every account before you update Claude Desktop** (`claude-multi-desktop quit --all`), so no running copy holds files the update replaces.
- **All accounts share one taskbar button.** They are the same `claude.exe`, so Windows groups their windows together; hover the button to pick one. Pinned launchers still keep their own icons.
- **The Claude Code CLI is ignored.** It is also called `claude.exe`, but only processes inside the Claude Desktop install folder count as open accounts.
- **Claude Desktop is found automatically** in `%LOCALAPPDATA%\AnthropicClaude` (where the standard installer and winget put it), `%LOCALAPPDATA%\Programs\Claude` or `%ProgramFiles%\Claude`.

## Claude Code across accounts

Because every account reads the same `%USERPROFILE%\.claude`, a skill or MCP server you set up once works in all of them, and the Claude Code sessions of every account appear in one session list. A session in your work window can send a message to a session in your personal window with Claude Code's `ListAgents` and `SendMessage` tools. `peers` shows which session belongs to which account:

```text
PS> claude-multi-desktop peers
ACCOUNT        STATUS SESSION
Personal       idle   trip planning
Work           busy   build fix
```

The bundled `account-handoff` plugin teaches Claude Code to do these hand-overs carefully, and to refuse to move work just because one account reached its usage limit:

```text
/plugin marketplace add Muhamed555/claude-multi-desktop-windows
/plugin install account-handoff@multi-desktop-windows
```

## Settings

All optional, set as environment variables:

| Variable | What it changes | Default |
|---|---|---|
| `CLAUDE_APP` | Path of the `claude.exe` to launch | found automatically |
| `CMD_APPS_DIR` | Folder the launchers go into | your Start menu's Programs folder |
| `CLAUDE_CONFIG_DIR` | The shared Claude Code folder `peers` reads | `%USERPROFILE%\.claude` |
| `CMD_QUIT_WAIT` | Seconds `quit` waits for a window that stays on screen | `20` |

## Troubleshooting

**"Claude Desktop (claude.exe) not found"**: install Claude Desktop, or point to it: `$env:CLAUDE_APP = 'D:\Apps\Claude\claude.exe'`.

**"running scripts is disabled on this system"**: you ran `install.ps1` directly. Use the `powershell -ExecutionPolicy Bypass -File .\install.ps1` line instead. The installed command itself is not affected.

**`claude-multi-desktop` is not recognized**: open a new terminal after installing, so it reads the updated `PATH`.

**A launcher stopped opening after Claude moved or was reinstalled**: run `claude-multi-desktop doctor --fix`. It points launchers at the claude.exe found now, redraws missing icons, and lists account folders that lost their launcher.

**I removed a launcher and want the account back**: `claude-multi-desktop add NAME` with the same name reuses its folder, sign-in and chats included. `doctor` lists such folders.

**`quit` says an account is still open**: a Claude window is still on screen, possibly asking about unsaved work. Answer it and run `quit` again, or use `quit NAME --force`.

## Development

```powershell
powershell -ExecutionPolicy Bypass -File tests\test.ps1                                # tool on Windows PowerShell 5.1
$env:CMD_TEST_SHELL = 'pwsh'; powershell -ExecutionPolicy Bypass -File tests\test.ps1  # tool on PowerShell 7
```

The harness itself always runs in Windows PowerShell 5.1 (it compiles its stand-in with `Add-Type -OutputAssembly`); `CMD_TEST_SHELL` picks which PowerShell runs the tool. The suite runs in a throwaway profile (its own `APPDATA`, `LOCALAPPDATA` and Start menu folder) with a small stand-in `claude.exe` it compiles itself, including stand-ins that refuse to close or hide to the tray. It never touches your real accounts or opens Claude.

GitHub Actions runs it on every push and pull request on Windows Server 2025, along with a parse check, a version check and an install/uninstall round trip. Starting the `windows` workflow by hand (**Actions → windows → Run workflow**) also installs the real Claude Desktop on the runner, opens two accounts and commits the screenshots in this README, with a log in [`screenshots/ci-log.txt`](screenshots/ci-log.txt).

Changes are listed in [CHANGELOG.md](CHANGELOG.md).

## Known limits

- One taskbar button for all accounts (see above).
- The `claude` icon style looks slightly soft: the Claude Desktop build tested (6.28899.6) exposes only a 32 px icon, which is scaled up. The `letter` and picture styles are sharp.
- Claude Desktop from the Microsoft Store or an MSIX package is untested; set `CLAUDE_APP` if it is installed somewhere else.

## Acknowledgements

The idea, the command set and the `account-handoff` plugin come from [claude-multi-desktop](https://github.com/jackson-cmd/claude-multi-desktop) by jackson-cmd, a macOS tool (MIT). This project reimplements it for Windows from scratch: Start menu shortcuts instead of app bundles, `.ico` icons drawn with System.Drawing, tray-aware quitting and a PowerShell test suite. On a Mac, use the original.

## License

MIT. See [LICENSE](LICENSE).
