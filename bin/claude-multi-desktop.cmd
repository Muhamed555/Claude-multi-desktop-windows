@echo off
rem claude-multi-desktop for Windows: runs the PowerShell script next to this folder.
rem The script lives one level up, so PowerShell never picks the .ps1 over this file on PATH.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0..\claude-multi-desktop.ps1" %*
exit /b %ERRORLEVEL%
