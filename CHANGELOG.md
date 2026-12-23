# Changelog

## 0.2.0

- **Works with the packaged (MSIX) Claude Desktop**, which 0.1.0 could not find. Launchers use its `claude-desktop.exe` alias, so they survive Claude's updates.
- With the packaged Claude, new accounts are kept in `%USERPROFILE%\.claude-multi-desktop`. Under AppData, Windows would store them inside the Claude package and delete them when Claude is uninstalled.
- `--default` launchers let Claude open its own folder instead of naming one. `doctor --fix` repairs launchers made by 0.1.0.
- `remove --delete-data` also deletes the copy Windows keeps inside the Claude package, and removes nothing at all when you decline.
- `doctor` no longer offers Claude's own `Claude-NativeHost` folder as an account.
- `install.ps1` prints the line that makes the command work in the window you installed from.
- `add` and the README explain how to sign in to an added account: by email with a code, because Windows sends Google's sign-in link to the main account.
- README: what is and is not known about account safety, with the terms it rests on.
- Privacy check (`tests\privacy.ps1`), PSScriptAnalyzer and OpenSSF Scorecard run in public on GitHub.
- Tests for the packaged Claude; `tests\run-all.ps1` runs everything at once.

## 0.1.0

First release: a Windows port of [jackson-cmd/claude-multi-desktop](https://github.com/jackson-cmd/claude-multi-desktop) 0.1.3 (macOS).

- Every command of the original: `add` (with `--default`, `--icon`, `--color`), `icon`, `rename`, `list`, `open`, `quit`, `doctor`, `peers`, `remove`.
- Launchers are Start menu shortcuts to claude.exe with `--user-data-dir`; icons are drawn as `.ico` files.
- `quit` closes each window, then ends what Claude Desktop leaves running in the tray; `--force` also ends a window that stays on screen.
- The Claude Code CLI (also `claude.exe`) is never counted as an open account.
- `install.ps1` installs for the current user without admin rights; `-Uninstall` removes it.
- Tested on Windows Server 2025 with Windows PowerShell 5.1 and PowerShell 7, and end to end with Claude Desktop 6.28899.6.
