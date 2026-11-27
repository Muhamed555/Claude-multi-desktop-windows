# Changelog

## 0.1.0

First release: a Windows port of [jackson-cmd/claude-multi-desktop](https://github.com/jackson-cmd/claude-multi-desktop) 0.1.3 (macOS).

- Every command of the original: `add` (with `--default`, `--icon`, `--color`), `icon`, `rename`, `list`, `open`, `quit`, `doctor`, `peers`, `remove`.
- Launchers are Start menu shortcuts to claude.exe with `--user-data-dir`; icons are drawn as `.ico` files.
- `quit` closes each window, then ends what Claude Desktop leaves running in the tray; `--force` also ends a window that stays on screen.
- The Claude Code CLI (also `claude.exe`) is never counted as an open account.
- `install.ps1` installs for the current user without admin rights; `-Uninstall` removes it.
- Tested on Windows Server 2025 with Windows PowerShell 5.1 and PowerShell 7, and end to end with Claude Desktop 6.28899.6.
