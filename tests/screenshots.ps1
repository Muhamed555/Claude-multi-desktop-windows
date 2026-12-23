# End-to-end run on a real Windows desktop (the CI runner): install Claude Desktop and this tool, make launchers,
# open two accounts side by side, quit them, and save screenshots plus a log to screenshots\.
# Not a unit test: it changes the current user's Start menu and installs software. Meant for a throwaway CI machine.
$ErrorActionPreference = 'Continue'
$Root = Split-Path -Parent $PSScriptRoot
$Out = Join-Path $Root 'screenshots'
New-Item -ItemType Directory -Force -Path $Out | Out-Null
$LogFile = Join-Path $Out 'ci-log.txt'
Set-Content -Path $LogFile -Value "claude-multi-desktop Windows end-to-end run, $(Get-Date -Format u)" -Encoding UTF8
function Log([string]$m) { Write-Host $m; Add-Content -Path $LogFile -Value $m -Encoding UTF8 }
function Run-Tool { $o = & $script:Cmd @args 2>&1 | ForEach-Object { "$_" }; Log "> claude-multi-desktop $($args -join ' ')"; $o | ForEach-Object { Log "  $_" }; Log "  (exit $LASTEXITCODE)" }

Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Add-Type @'
using System; using System.Runtime.InteropServices;
public static class Win {
  [DllImport("user32.dll")] public static extern bool MoveWindow(IntPtr h, int x, int y, int w, int hh, bool repaint);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int cmd);
}
'@
$Screen = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
Log "OS: $([Environment]::OSVersion.VersionString); PowerShell $($PSVersionTable.PSVersion); screen $($Screen.Width)x$($Screen.Height)"

function Shot([string]$name) {
  try {
    $bmp = New-Object System.Drawing.Bitmap -ArgumentList $Screen.Width, $Screen.Height
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.CopyFromScreen($Screen.Left, $Screen.Top, 0, 0, $bmp.Size); $g.Dispose()
    $bmp.Save((Join-Path $Out "$name.png"), [System.Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose()
    Log "screenshot: $name.png"
  } catch { Log "screenshot $name failed: $_" }
}
function Hide-All { (New-Object -ComObject Shell.Application).MinimizeAll(); Start-Sleep -Seconds 1 }
function Window-Of([int]$procId, [int]$secs) {
  $end = (Get-Date).AddSeconds($secs)
  while ((Get-Date) -lt $end) {
    $p = Get-Process -Id $procId -ErrorAction SilentlyContinue
    if (-not $p) { return [IntPtr]::Zero }
    $p.Refresh(); if ($p.MainWindowHandle -ne [IntPtr]::Zero) { return $p.MainWindowHandle }
    Start-Sleep -Milliseconds 500
  }
  [IntPtr]::Zero
}
function Place([IntPtr]$h, [int]$x, [int]$y, [int]$w, [int]$hh) {
  if ($h -eq [IntPtr]::Zero) { return }
  [Win]::ShowWindow($h, 9) | Out-Null; [Win]::MoveWindow($h, $x, $y, $w, $hh, $true) | Out-Null; [Win]::SetForegroundWindow($h) | Out-Null
}
function Main-Pid([string]$dirPart) { # the Claude main process whose --user-data-dir contains DIRPART
  $p = Get-CimInstance Win32_Process -Filter "Name='claude.exe'" | Where-Object { $_.CommandLine -notmatch '--type=' -and $_.CommandLine -like "*$dirPart*" } | Select-Object -First 1
  if ($p) { [int]$p.ProcessId } else { 0 }
}

# 1. Install Claude Desktop (best effort; the log records where it landed)
$real = $false
$known = Join-Path $env:LOCALAPPDATA 'AnthropicClaude\claude.exe'
$alias = Join-Path $env:LOCALAPPDATA 'Microsoft\WindowsApps\claude-desktop.exe'   # the packaged (MSIX) Claude
function Test-Installed { (Test-Path $known) -or (Test-Path $alias) }
if (Get-Command winget -ErrorAction SilentlyContinue) {
  Log 'Installing Claude Desktop with winget...'
  winget install --id Anthropic.Claude -e --silent --accept-package-agreements --accept-source-agreements --disable-interactivity 2>&1 | Select-Object -Last 5 | ForEach-Object { Log "  $_" }
} else { Log 'winget is not available' }
if (-not (Test-Installed)) {
  Log 'Trying the installer from claude.ai...'
  try {
    $setup = Join-Path $env:RUNNER_TEMP 'Claude-Setup.exe'
    Invoke-WebRequest -UseBasicParsing -Uri 'https://claude.ai/api/desktop/win32/x64/exe/latest/redirect' -OutFile $setup
    Start-Process $setup -ArgumentList '--silent' -Wait
  } catch { Log "  download or install failed: $_" }
}
$end = (Get-Date).AddSeconds(120); while (-not (Test-Installed) -and (Get-Date) -lt $end) { Start-Sleep -Seconds 2 }
Log 'Where claude.exe is:'
foreach ($d in @("$env:LOCALAPPDATA\AnthropicClaude", "$env:LOCALAPPDATA\Programs", $env:ProgramFiles)) {
  Get-ChildItem -LiteralPath $d -Filter 'claude.exe' -Recurse -Depth 3 -ErrorAction SilentlyContinue | ForEach-Object { Log "  $($_.FullName)" }
}
Get-AppxPackage -Name '*Claude*' -ErrorAction SilentlyContinue | ForEach-Object { Log "  appx: $($_.PackageFullName) at $($_.InstallLocation)" }
if (Test-Installed) { $real = $true; Log 'Claude Desktop is installed.' }
else {
  # Fall back to a stand-in window so the launcher flow can still be shown; every caption says so.
  Log 'Claude Desktop could not be installed here; using a stand-in claude.exe for the screenshots.'
  $stand = "$env:LOCALAPPDATA\AnthropicClaude"; New-Item -ItemType Directory -Force -Path $stand | Out-Null
  Add-Type -OutputAssembly "$stand\claude.exe" -OutputType WindowsApplication -ReferencedAssemblies System.Windows.Forms, System.Drawing -TypeDefinition @'
using System; using System.Drawing; using System.Windows.Forms;
public static class StandIn { [STAThread] public static void Main(string[] a) {
  var f = new Form(); f.Text = "Stand-in for Claude Desktop " + string.Join(" ", a); f.BackColor = Color.FromArgb(250, 249, 245);
  var l = new Label(); l.Dock = DockStyle.Fill; l.TextAlign = ContentAlignment.MiddleCenter; l.Font = new Font("Segoe UI", 14);
  l.Text = "Stand-in for Claude Desktop\n(the real app could not be installed on this CI machine)\n\n" + string.Join(" ", a); f.Controls.Add(l);
  Application.Run(f); } }
'@
}

# 2. Install the tool the way a user would, then use the installed command
& (Join-Path $Root 'install.ps1') | ForEach-Object { Log "  $_" }
$script:Cmd = Join-Path $env:LOCALAPPDATA 'Programs\claude-multi-desktop\bin\claude-multi-desktop.cmd'
Run-Tool version
if ($real) { Start-Sleep -Seconds 10 }   # the installer may have opened Claude in the default account
Run-Tool list
Run-Tool quit --all --force

# 3. Launchers: two new accounts and one for the account already in use
Run-Tool add Work --icon claude --color 3B6FD8
Run-Tool add Personal --color 2E9D6A
Run-Tool add Main --default --icon claude --color D2504B
Run-Tool doctor

# 4. The launchers in the Start menu folder, as large icons
$programs = Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs'
Hide-All
Start-Process explorer.exe -ArgumentList "`"$programs`""
Start-Sleep -Seconds 4
foreach ($w in (New-Object -ComObject Shell.Application).Windows()) {
  try { if ($w.Document.Folder.Self.Path -eq $programs) { $w.Document.CurrentViewMode = 1; $w.Document.IconSize = 96; Place ([IntPtr]$w.HWND) 0 0 $Screen.Width $Screen.Height } } catch { }
}
Start-Sleep -Seconds 2
Shot '01-launchers-in-start-menu'
Get-Process explorer -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowTitle } | ForEach-Object { $_.CloseMainWindow() | Out-Null }

# 5. Two accounts open side by side, each in its own window and sign-in
Hide-All
Run-Tool open Work
Start-Sleep -Seconds 3
Run-Tool open Personal
Start-Sleep -Seconds 3
$w1 = Window-Of (Main-Pid 'Claude-Work') 90
$w2 = Window-Of (Main-Pid 'Claude-Personal') 90
Log "windows: Work=$w1 Personal=$w2"
Start-Sleep -Seconds 15   # let both finish loading their sign-in page
$half = [int]($Screen.Width / 2)
Place $w1 0 0 $half $Screen.Height
Place $w2 $half 0 ($Screen.Width - $half) $Screen.Height
Start-Sleep -Seconds 3
Shot '02-two-accounts-side-by-side'
Run-Tool list

# 6. The command in a terminal: list (both open), peers, then quit every account
Hide-All
$demo = @"
`$host.UI.RawUI.WindowTitle = 'claude-multi-desktop'
function prompt { 'PS> ' }
Write-Host 'PS> claude-multi-desktop list' -ForegroundColor Yellow; & '$script:Cmd' list
Write-Host ''; Write-Host 'PS> claude-multi-desktop quit --all' -ForegroundColor Yellow; & '$script:Cmd' quit --all
Write-Host ''; Write-Host 'PS> claude-multi-desktop list' -ForegroundColor Yellow; & '$script:Cmd' list
"@
$demoFile = Join-Path $env:RUNNER_TEMP 'demo.ps1'; Set-Content -Path $demoFile -Value $demo -Encoding UTF8
$term = Start-Process powershell.exe -ArgumentList '-NoProfile', '-NoExit', '-ExecutionPolicy', 'Bypass', '-File', "`"$demoFile`"" -PassThru
Start-Sleep -Seconds 3
# On Windows 11 / Server 2025 the console opens in Windows Terminal, which owns the window, not powershell.exe.
$wt = Get-Process WindowsTerminal -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowHandle -ne [IntPtr]::Zero } | Select-Object -First 1
$tw = if ($wt) { $wt.MainWindowHandle } else { Window-Of $term.Id 20 }
Place $tw 0 0 $Screen.Width $Screen.Height
Start-Sleep -Seconds 30   # quit --all waits up to 20 s for each window
Shot '03-terminal-list-and-quit'
Stop-Process -Id $term.Id -Force -ErrorAction SilentlyContinue
Run-Tool list
Run-Tool quit --all --force

# 7. The icons the tool drew, rendered large
$icons = @(Get-ChildItem (Join-Path $env:LOCALAPPDATA 'claude-multi-desktop\icons') -Filter '*.ico' | Sort-Object Name)
if ($icons.Count) {
  $cell = 300
  $bmp = New-Object System.Drawing.Bitmap -ArgumentList ($cell * $icons.Count), 360
  $g = [System.Drawing.Graphics]::FromImage($bmp); $g.Clear([System.Drawing.Color]::White); $g.TextRenderingHint = 'AntiAliasGridFit'
  $font = New-Object System.Drawing.Font -ArgumentList 'Segoe UI', 16
  for ($i = 0; $i -lt $icons.Count; $i++) {
    $b = [IO.File]::ReadAllBytes($icons[$i].FullName)   # frame 0 is the 256 px PNG (see Make-Icon)
    $img = [System.Drawing.Image]::FromStream((New-Object IO.MemoryStream -ArgumentList $b, ([BitConverter]::ToInt32($b, 18)), ([BitConverter]::ToInt32($b, 14))))
    $g.DrawImage($img, [single]($i * $cell + 22), [single]20, [single]256, [single]256)
    $g.DrawString(($icons[$i].BaseName -replace '-[0-9a-f]{8}$', ''), $font, [System.Drawing.Brushes]::Black, [single]($i * $cell + 22), [single]300)
  }
  $g.Dispose(); $bmp.Save((Join-Path $Out '04-icons.png'), [System.Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose()
  Log 'rendered: 04-icons.png'
}
Log "Real Claude Desktop used: $real"
