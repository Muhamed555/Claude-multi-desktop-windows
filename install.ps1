# Install claude-multi-desktop for the current user: copies it to %LOCALAPPDATA%\Programs\claude-multi-desktop
# and adds its bin folder to your user PATH. No admin rights needed. Uninstall: .\install.ps1 -Uninstall
param([switch]$Uninstall)
$ErrorActionPreference = 'Stop'
$dest = Join-Path $env:LOCALAPPDATA 'Programs\claude-multi-desktop'
$bin = Join-Path $dest 'bin'
$path = [Environment]::GetEnvironmentVariable('Path', 'User')
$parts = @(([string]$path).Split(';') | Where-Object { $_ })

if ($Uninstall) {
  if (Test-Path -LiteralPath $dest) { Remove-Item -LiteralPath $dest -Recurse -Force }
  [Environment]::SetEnvironmentVariable('Path', (($parts | Where-Object { $_ -ne $bin }) -join ';'), 'User')
  Write-Output "Removed $dest (your launchers and account folders are kept)"
  return
}

New-Item -ItemType Directory -Force -Path $bin | Out-Null
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'claude-multi-desktop.ps1') -Destination $dest -Force
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'bin\claude-multi-desktop.cmd') -Destination $bin -Force
# A downloaded ZIP marks every file as "from the internet"; clear that on the installed copies.
Get-ChildItem -LiteralPath $dest -Recurse -File | Unblock-File
if ($parts -notcontains $bin) { [Environment]::SetEnvironmentVariable('Path', (@($parts) + $bin) -join ';', 'User') }
Write-Output "Installed to $dest"
# A window that is already open keeps its old PATH, and so does every new tab of the app that hosts it.
if (@($env:Path.Split(';')) -notcontains $bin) {
  Write-Output 'To use it in this window, run this line first (a new PowerShell window from the Start menu does not need it):'
  Write-Output '  $env:Path += ";$env:LOCALAPPDATA\Programs\claude-multi-desktop\bin"'
}
Write-Output 'Then: claude-multi-desktop add Work'
