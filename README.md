<div align="center">

# Claude Multi Desktop for Windows

**Your work and personal Claude accounts, open side by side on one Windows PC.**<br>
No signing out, no second Windows user, no virtual machine.

[![Tests](https://github.com/Muhamed555/Claude-multi-desktop-windows/actions/workflows/windows.yml/badge.svg)](https://github.com/Muhamed555/Claude-multi-desktop-windows/actions/workflows/windows.yml)
[![Security](https://github.com/Muhamed555/Claude-multi-desktop-windows/actions/workflows/security.yml/badge.svg)](https://github.com/Muhamed555/Claude-multi-desktop-windows/actions/workflows/security.yml)
[![OpenSSF Scorecard](https://api.scorecard.dev/projects/github.com/Muhamed555/Claude-multi-desktop-windows/badge)](https://scorecard.dev/viewer/?uri=github.com/Muhamed555/Claude-multi-desktop-windows)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)<br>
![Windows 10 and 11](https://img.shields.io/badge/Windows-10%20%7C%2011-0078D4.svg)
![PowerShell 5.1 and 7](https://img.shields.io/badge/PowerShell-5.1%20%7C%207-5391FE.svg)
![No network code](https://img.shields.io/badge/network%20code-none-2E9D6A.svg)
[![Stars](https://img.shields.io/github/stars/Muhamed555/Claude-multi-desktop-windows?style=flat)](https://github.com/Muhamed555/Claude-multi-desktop-windows/stargazers)

[**Install**](#install) · [**First steps**](#your-first-five-minutes) · [**Is my account safe?**](#is-my-account-safe) · [**Privacy**](#privacy) · [**Commands**](#everyday-commands) · [**Troubleshooting**](#troubleshooting)

</div>

![Two Claude Desktop accounts, each signed in separately, open side by side on Windows](screenshots/02-two-accounts-side-by-side.png)

<sub>Two accounts running at once on a real Windows machine, each window at its own sign-in screen. Taken automatically by this repository's CI.</sub>

## The problem

Claude Desktop for Windows holds one sign-in at a time. Start it a second time and the window you already have comes back to the front. If your employer gave you a seat under your work email and you also pay for a personal account, you end up signing out and back in all day.

## What this does

`claude-multi-desktop` adds a Start menu entry per account: **Claude Work**, **Claude Personal**, whatever you name them. Each one opens the Claude Desktop you already installed with its own private data folder, so every account keeps its own sign-in, chats and settings, and all of them can be open at once.

- **No admin rights.** It installs into your user profile only.
- **Nothing patched or copied.** Every entry is a plain Windows shortcut to the Claude you already have. Claude's own updates reach every account.
- **Nothing in the background.** No service, no tray app, no scheduled task.
- **One Claude Code setup for all accounts.** Skills, `CLAUDE.md`, memory and MCP servers in `%USERPROFILE%\.claude` work in every account, and Claude Code sessions in different accounts can hand work to each other.
- **One readable script.** Plain PowerShell that runs on the Windows PowerShell 5.1 built into Windows, or on PowerShell 7.

> **Unofficial.** Not made by or affiliated with Anthropic. It exists so one person can use accounts they are entitled to (typically work and personal) without signing in and out. Do not use it to share accounts or to get around usage limits.

## Is my account safe?

**Nobody outside Anthropic can promise that an account will never be suspended, and this project does not.** Here is what can be checked.

**What the tool does to your account: nothing.** It makes shortcuts that start Claude with a different data folder, using `--user-data-dir`, a standard switch of the Chromium engine Claude Desktop is built on. You sign in yourself, in Claude's own window.

| Claim | Check it yourself |
|---|---|
| It has no network code, and names no sign-in or cookie file | The [privacy check](#privacy) fails if that changes; the tool is [one script](claude-multi-desktop.ps1) you can read |
| It does not change the Claude app | The app's signature still reads `Valid`: `Get-AuthenticodeSignature "$((Get-AppxPackage Claude).InstallLocation)\app\Claude.exe"` (packaged app) |
| It adds no extra use of Claude | It never sends a message or signs in; it only opens and closes windows |

**What Anthropic's rules say** (read on 23 December 2026; they change, so read the current text):

| Topic | Source |
|---|---|
| One person having a work and a personal account | Neither the [Consumer Terms](https://www.anthropic.com/legal/consumer-terms) nor the [Usage Policy](https://www.anthropic.com/legal/aup) forbids it, and neither expressly allows it. The Help Center lets one phone number verify [up to three accounts](https://support.claude.com/en/articles/8287232-verify-your-phone-number) |
| Running Claude Desktop with separate data folders | Not mentioned: neither approved nor forbidden |
| Several accounts used to avoid detection, guardrails or a ban | **Forbidden** by the Usage Policy |
| Sharing your login, or letting someone else use your account | **Forbidden** by the Consumer Terms |
| Bypassing Anthropic's "systems or protective measures" | **Forbidden** by the Consumer Terms. Switching accounts to get past a usage limit could be read this way |
| Suspension | Anthropic may suspend without notice if it believes its terms were broken. You can [appeal](https://support.claude.com/en/articles/8241253) |

**To keep the risk low:** use only accounts that are yours or that your employer gave you, do not rotate accounts when one reaches its limit, never open a new account after a ban, and follow your employer's rules for the work account. An administrator may be able to see and control an account on a work email.

**Want no doubt at all?** Use an official route. If both accounts use the same email address (an individual plan and a Team or Enterprise seat), Claude [switches between them](https://support.claude.com/en/articles/13189465-log-in-to-your-claude-account) from the menu under your initials. Or keep one account in Claude Desktop and the other at claude.ai in your browser.

## Privacy

The tool collects nothing and sends nothing: no analytics, no update check, no account of its own. Claude Desktop still talks to Anthropic exactly as it does without this tool.

**What the tool reads:** its own shortcuts, the list of running Claude processes, the Claude app's icon, and, only for `peers`, your Claude Code session records (it shows each session's name, status and account), and a picture if you choose one as an icon. **What it writes:** shortcuts, icons, an empty parent folder for accounts, and its own install folder plus one `PATH` entry. **What it deletes:** an account folder, only when you run `remove --delete-data`.

Every push is checked in public:

| Check | What it tells you |
|---|---|
| [Privacy check](tests/privacy.ps1) | Lists every command, .NET type and program the scripts use, and fails on anything outside a short approved list. No network command is on it |
| [PSScriptAnalyzer](https://github.com/PowerShell/PSScriptAnalyzer) | Microsoft's PowerShell scanner finds no errors and no unsafe password or code-execution patterns |
| [OpenSSF Scorecard](https://scorecard.dev/viewer/?uri=github.com/Muhamed555/Claude-multi-desktop-windows) | An independent rating of how this repository is maintained |

Run the privacy check on your own copy before you install it:

```powershell
powershell -ExecutionPolicy Bypass -File tests\privacy.ps1
```

**What no scanner can prove:** that Anthropic will never act on an account, or that Claude Desktop itself is private. Also, accounts are separate from each other, not hidden from this PC: any program running as your Windows user can read the account folders, just as it can with a normal Claude install.

## Install

You need Windows 10 or 11 and [Claude Desktop](https://claude.ai/download). Both kinds of install work: the current packaged app (MSIX) and the older `.exe` one.

**With git:**

```powershell
git clone https://github.com/Muhamed555/claude-multi-desktop-windows
cd claude-multi-desktop-windows
powershell -ExecutionPolicy Bypass -File .\install.ps1
```

**Without git:** on this page click **Code → Download ZIP**, extract it, right-click the extracted folder's background → **Open in Terminal**, and run the last line above.

Then open a **new** PowerShell window from the Start menu, so it picks up the new `PATH`. To keep using the window you installed from, run this there once:

```powershell
$env:Path += ";$env:LOCALAPPDATA\Programs\claude-multi-desktop\bin"
```

The installer copies the tool to `%LOCALAPPDATA%\Programs\claude-multi-desktop` and adds it to your user `PATH`. `-ExecutionPolicy Bypass` applies to that single run and changes no system setting.

**Update:** get the new version, run the same line again, then `claude-multi-desktop doctor --fix`.

**Uninstall:** `powershell -ExecutionPolicy Bypass -File .\install.ps1 -Uninstall`. Launchers and account data stay; remove them first with `claude-multi-desktop remove NAME` if you want them gone too.

## Your first five minutes

```powershell
claude-multi-desktop add Work           # creates "Claude Work" in the Start menu
claude-multi-desktop open Work          # a fresh Claude window opens: sign in with your work account
claude-multi-desktop add Personal --default   # an entry for the account Claude was already signed in to
```

Press <kbd>Win</kbd>, type **Claude Work**, and right-click it → **Pin to taskbar** or **Pin to Start**. From now on you start each account like any other app, in any order, as often as you like.

![The launchers in the Start menu folder, each with its own icon](screenshots/01-launchers-in-start-menu.png)

`--default` matters: it makes a launcher for the sign-in Claude Desktop already has, instead of a new empty one. Without it, every launcher starts signed out.

### Signing in to an added account

**Do not use "Continue with Google" in an added account.** The browser finishes with an **Open Claude** button, and Windows always sends that to your main account, because the link does not say which window asked. If you land in your main window, close the browser tab and approve nothing there.

Use email instead, with your phone:

1. In the **new** Claude window, enter the account's email address and choose **Continue with email**. For an account you normally open with Google, use that Google address.
2. Open the email **on your phone**, not on this PC, and tap the sign-in link. It shows a verification code.
3. Type the code into the new Claude window.

This is Claude's [documented way](https://support.claude.com/en/articles/13189465-log-in-to-your-claude-account) to sign in when the email is opened on another device. You only do it once per account; the window stays signed in afterwards.

## Remove or replace an account

To delete an added account from this PC and start a fresh one:

1. In that account's Claude window, **log out**. Deleting files alone does not end the sign-in on Anthropic's side.
2. Close it: `claude-multi-desktop quit Work`
3. Delete the launcher and its folder: `claude-multi-desktop remove Work --delete-data`. It asks you to type the name first.
4. Make the new one: `claude-multi-desktop add Personal`, then `claude-multi-desktop open Personal`

Step 3 cannot be undone. It deletes the sign-in, settings and anything Claude kept only on this PC, such as the account's Claude Code session list. It does **not** delete your Claude account, or the chats stored on claude.ai. Your main account can never be deleted this way.

Other options:

- **Only a new name:** `claude-multi-desktop rename Work Office` keeps everything.
- **Hide the launcher, keep the sign-in:** `claude-multi-desktop remove Work`. `add Work` brings it back.
- **A different account in the same window:** log out there and sign in with the other one.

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
| An added account: sign-in, chats, settings | `%USERPROFILE%\.claude-multi-desktop\Claude-NAME` (packaged Claude) or `%APPDATA%\Claude-NAME` (older `.exe` install) |
| The account Claude used before you installed this | wherever Claude keeps it; this tool never moves or deletes it |
| Drawn icons | `%LOCALAPPDATA%\claude-multi-desktop\icons` |
| The tool itself | `%LOCALAPPDATA%\Programs\claude-multi-desktop` |
| Claude Code setup shared by every account | `%USERPROFILE%\.claude` |

`claude-multi-desktop list` prints the real folder of every account. **Treat those folders like passwords:** each one holds a sign-in, so do not share or upload them.

A launcher is the only record this tool keeps: the shortcut names the account folder, and its comment holds the icon style and colour. Removing a launcher never deletes the account unless you add `--delete-data`, so `add NAME` with the same name brings it back, still signed in.

## How it behaves on Windows

- **Claude goes to the tray when you close its window**, and keeps running there. `quit` handles this: it asks each window to close, so Claude saves its state, and after a few seconds ends whatever is only left in the tray. If a window stays on screen (Claude may be asking you something), `quit` stops and tells you; answer it, or add `--force`.
- **Quit every account before you update Claude Desktop** (`claude-multi-desktop quit --all`), so no running copy holds files the update replaces. This also ends Claude Code sessions running in those windows.
- **All accounts share one taskbar button.** They are the same `claude.exe`, so Windows groups their windows together; hover the button to pick one. Pinned launchers still keep their own icons.
- **The Claude Code CLI is ignored.** It is also called `claude.exe`, but only processes inside the Claude Desktop install folder count as open accounts.
- **Claude Desktop is found automatically**: first the packaged app, through its `claude-desktop.exe` alias, then `%LOCALAPPDATA%\AnthropicClaude`, `%LOCALAPPDATA%\Programs\Claude` and `%ProgramFiles%\Claude`.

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

**Google sign-in opens my main Claude instead of the new one**: Windows does that for every added account. [Sign in with email](#signing-in-to-an-added-account) instead.

**"Claude Desktop (claude.exe) not found"**: install Claude Desktop. If it is installed, check that **Claude** is on under Windows **Settings → Apps → Advanced app settings → App execution aliases**. For a copy somewhere else, point to it: `$env:CLAUDE_APP = 'D:\Apps\Claude\claude.exe'`.

**The launcher for my usual account opens signed out**: it was made by version 0.1.0, before Claude moved its data. Run `claude-multi-desktop doctor --fix`.

**"running scripts is disabled on this system"**: you ran `install.ps1` directly. Use the `powershell -ExecutionPolicy Bypass -File .\install.ps1` line instead. The installed command itself is not affected.

**`claude-multi-desktop` is not recognized**: the window is older than the install. Open a new PowerShell window from the Start menu. A new tab in a terminal inside another app, such as Claude or VS Code, is not enough until you restart that app; the `$env:Path` line under [Install](#install) works there.

**A launcher stopped opening after Claude moved or was reinstalled**: run `claude-multi-desktop doctor --fix`. It points launchers at the claude.exe found now, redraws missing icons, and lists account folders that lost their launcher.

**I removed a launcher and want the account back**: `claude-multi-desktop add NAME` with the same name reuses its folder, sign-in and chats included. `doctor` lists such folders.

**`quit` says an account is still open**: a Claude window is still on screen, possibly asking about unsaved work. Answer it and run `quit` again, or use `quit NAME --force`.

## Development

```powershell
powershell -ExecutionPolicy Bypass -File tests\run-all.ps1
```

This runs every test on Windows PowerShell 5.1 and PowerShell 7 at the same time. Each part uses a throwaway profile and a small stand-in `claude.exe` it compiles itself, including stand-ins that refuse to close or hide to the tray. The tests never open Claude or touch your accounts.

| Tested | How |
|---|---|
| Packaged Claude 19.39161.7 on Windows 11 | By hand: two new accounts open next to the normal one, up to their sign-in page; `list`, `doctor`, `peers`, `quit`, `remove --delete-data` |
| `.exe` Claude 6.28899.6 on Windows Server 2025 | GitHub Actions, up to the sign-in page ([log](screenshots/ci-log.txt), version 0.1.0) |
| Signing in to a second account by email code | By hand, with the packaged Claude on Windows 11 |
| Every command, both kinds of install, PowerShell 5.1 and 7 | The test suite, on every push and pull request |

Not tested: Windows 10, and Claude updating itself while several accounts are open.

Starting the `windows` workflow by hand (**Actions → windows → Run workflow**) installs the real Claude Desktop on the runner, opens two accounts and commits fresh screenshots.

Changes are listed in [CHANGELOG.md](CHANGELOG.md).

## Known limits

- One taskbar button for all accounts (see above).
- Links that open Claude from the browser (`claude://`) always go to your main account. That rules out Google sign-in in added accounts ([use email](#signing-in-to-an-added-account)), and connectors that finish signing in through such a link may be affected too.
- `--user-data-dir` is not a documented Claude Desktop feature, so a future Claude version could stop honouring it.
- The `claude` icon style looks slightly soft with the older `.exe` install, which exposes only a 32 px icon.

## Acknowledgements

The idea, the command set and the `account-handoff` plugin come from [claude-multi-desktop](https://github.com/jackson-cmd/claude-multi-desktop) by jackson-cmd, a macOS tool (MIT). This project reimplements it for Windows from scratch: Start menu shortcuts instead of app bundles, `.ico` icons drawn with System.Drawing, tray-aware quitting and a PowerShell test suite. On a Mac, use the original.

## License

MIT. See [LICENSE](LICENSE).
