# Tests for claude-multi-desktop on Windows. They run in a throwaway APPDATA, LOCALAPPDATA and USERPROFILE with a
# stand-in claude.exe, and never open Claude Desktop. Run with Windows PowerShell 5.1:  powershell -File tests\test.ps1
# CMD_TEST_SHELL=pwsh runs the tool itself with PowerShell 7 instead. -Part 1 or -Part 2 runs one half; run-all.ps1
# runs every half and shell at the same time.
param([ValidateSet(0, 1, 2)][int]$Part = 0)
$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent $PSScriptRoot
$Tool = Join-Path $Root 'claude-multi-desktop.ps1'
$Shim = Join-Path $Root 'bin\claude-multi-desktop.cmd'
$Shell = if ($env:CMD_TEST_SHELL) { $env:CMD_TEST_SHELL } else { 'powershell.exe' }
# ponytail: GetTempPath can be an 8.3 short path (C:\Users\RUNNER~1) that never matches the long paths Windows reports
# for processes; RUNNER_TEMP is long. Elsewhere set CMD_TEST_TMP to a long-named folder if your TEMP is short.
$base = if ($env:CMD_TEST_TMP) { $env:CMD_TEST_TMP } elseif ($env:RUNNER_TEMP) { $env:RUNNER_TEMP } else { [IO.Path]::GetTempPath() }
$T = Join-Path $base ('cmd-test-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
New-Item -ItemType Directory -Path "$T\Claude", "$T\roaming", "$T\local", "$T\home" | Out-Null

$env:APPDATA = "$T\roaming"; $env:LOCALAPPDATA = "$T\local"; $env:USERPROFILE = "$T\home"
$env:CMD_APPS_DIR = "$T\apps"; $env:CLAUDE_APP = "$T\Claude\claude.exe"; $env:CLAUDE_CONFIG_DIR = "$T\home\.claude"
$Support = $env:APPDATA

# A stand-in for Claude: a window that closes when asked (WM_CLOSE); with STUBBORN set it refuses and stays on screen,
# with TRAY set it hides and keeps running, as the real Claude Desktop does on Windows.
Add-Type -OutputAssembly $env:CLAUDE_APP -OutputType WindowsApplication -ReferencedAssemblies System.Windows.Forms -TypeDefinition @'
using System; using System.Windows.Forms;
public static class StandInClaude {
  [STAThread] public static void Main() {
    var f = new Form(); f.Text = "Stand-in Claude"; f.Width = 360; f.Height = 140;
    if (Environment.GetEnvironmentVariable("STUBBORN") != null) f.FormClosing += (s, e) => { e.Cancel = true; };
    if (Environment.GetEnvironmentVariable("TRAY") != null) f.FormClosing += (s, e) => { e.Cancel = true; f.Hide(); };
    Application.Run(f);
  }
}
'@
$script:stubs = @()
function Start-Claude([string]$dir) {
  $a = @{ FilePath = $env:CLAUDE_APP; PassThru = $true }
  if ($dir) { $a.ArgumentList = "--user-data-dir=`"$dir`"" }
  $p = Start-Process @a
  $script:stubs += $p.Id
  Start-Sleep -Milliseconds 1200
  $p
}
function Stop-StandIns { foreach ($i in $script:stubs) { Stop-Process -Id $i -Force -ErrorAction SilentlyContinue }; $script:stubs = @() }

$script:pass = 0; $script:fail = 0; $script:Out = ''
function Run {
  $old = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
  $o = & $Shell -NoProfile -ExecutionPolicy Bypass -File $Tool @args 2>&1 | ForEach-Object { "$_" }
  $code = $LASTEXITCODE; $ErrorActionPreference = $old
  $script:Out = ($o -join "`n")
  $code
}
function Check([string]$name, [scriptblock]$b) {
  $r = $false; try { $r = [bool](& $b) } catch { $script:Out = "$_" }
  if ($r) { $script:pass++; Write-Host "  ok    $name" }
  else { $script:fail++; Write-Host "  FAIL  $name"; if ($script:Out) { $script:Out -split "`n" | ForEach-Object { Write-Host "          $_" } } }
}
function Lnk([string]$n) { (New-Object -ComObject WScript.Shell).CreateShortcut("$env:CMD_APPS_DIR\Claude $n.lnk") }
function IconOf([string]$n) { (Lnk $n).IconLocation -replace ',-?\d+$', '' }
# An .ico with 4 frames whose 256 px frame decodes as a 256x256 PNG (read by hand: see Read-IconBitmap in the tool).
function Valid-Icon([string]$p) {
  if (-not $p -or -not (Test-Path -LiteralPath $p)) { return $false }
  Add-Type -AssemblyName System.Drawing
  $b = [IO.File]::ReadAllBytes($p)
  if ([BitConverter]::ToUInt16($b, 2) -ne 1 -or [BitConverter]::ToUInt16($b, 4) -ne 4 -or $b[6] -ne 0) { return $false }
  $len = [BitConverter]::ToInt32($b, 14); $off = [BitConverter]::ToInt32($b, 18)
  $img = [System.Drawing.Image]::FromStream((New-Object IO.MemoryStream -ArgumentList $b, $off, $len))
  $img.Width -eq 256 -and $img.Height -eq 256
}
function Has([string]$text) { $script:Out.Contains($text) }
function Line([string]$re) { [bool](($script:Out -split "`n") -match $re) }

try {
  Write-Host "claude-multi-desktop tests (tool runs in $Shell)"

  if ($Part -ne 2) {
  Check 'version prints' { (Run version) -eq 0 -and (Has '(Windows)') }
  Check 'help prints' { (Run help) -eq 0 -and (Has 'Usage:') }

  # add
  Check 'add Work' { (Run add Work) -eq 0 }
  Check 'launcher shortcut exists' { Test-Path "$env:CMD_APPS_DIR\Claude Work.lnk" }
  Check 'launcher is marked as ours' { (Lnk Work).Description.StartsWith('claude-multi-desktop launcher') }
  Check 'launcher points at its own folder' { (Lnk Work).Arguments -eq "--user-data-dir=`"$Support\Claude-Work`"" }
  Check 'launcher opens the Claude found' { (Lnk Work).TargetPath -eq $env:CLAUDE_APP }
  Check 'icon was drawn' { Valid-Icon (IconOf Work) }
  Check 'add a name with a space' { (Run add 'Client A' --color '#2E9D6A') -eq 0 }
  Check 'colour is recorded' { (Lnk 'Client A').Description.Contains('color=2E9D6A') }
  Check 'add a launcher for the default account' { (Run add Main --default) -eq 0 }
  Check 'default launcher lets Claude pick its own folder' { (Lnk Main).Arguments -eq '' -and (Lnk Main).Description.Contains('account=default') }

  # refusals
  Check 'refuse a duplicate name' { (Run add Work) -ne 0 }
  Check 'refuse a second launcher for the same account' { (Run add Main2 --default) -ne 0 }
  Check 'refuse a slash in the name' { (Run add 'a/b') -ne 0 }
  Check 'refuse a backslash in the name' { (Run add 'a\b') -ne 0 }
  Check 'refuse a quote in the name' { (Run add 'a\"b') -ne 0 }
  Check 'refuse a dollar sign in the name' { (Run add 'a$b') -ne 0 }
  Check 'refuse names ending in 3p' { (Run add Team-3p) -ne 0 }
  Check 'refuse the name of a folder Claude uses itself' { (Run add NativeHost) -ne 0 }
  Check 'refuse a bad colour' { (Run add Blue --color nothex) -ne 0 }
  Check 'refuse an unknown command' { (Run frobnicate) -ne 0 }
  Check 'refuse opening a missing launcher' { (Run open Nobody) -ne 0 }
  Check 'a refused name creates no launcher' { -not (Test-Path "$env:CMD_APPS_DIR\Claude Team-3p.lnk") }

  # list
  Check 'list runs' { (Run list) -eq 0 }
  foreach ($n in 'Claude Work', 'Claude Client A', 'Claude Main') { Check "list shows $n" ([scriptblock]::Create("Has '$n'")) }

  # icons: the Claude icon with a badge, any picture, a new colour later
  Add-Type -AssemblyName System.Drawing
  $png = "$T\picture.png"
  $b = New-Object System.Drawing.Bitmap -ArgumentList 120, 80
  $g = [System.Drawing.Graphics]::FromImage($b); $g.Clear([System.Drawing.Color]::Orange); $g.Dispose(); $b.Save($png); $b.Dispose()
  Check 'add with the Claude icon and a badge' { (Run add Badge --icon claude) -eq 0 }
  Check 'Claude icon was drawn' { Valid-Icon (IconOf Badge) }
  Check 'icon style is recorded' { (Lnk Badge).Description.Contains('icon=claude') }
  Check 'add with a picture' { (Run add Picture --icon $png) -eq 0 }
  Check 'picture icon was drawn' { Valid-Icon (IconOf Picture) }
  Check 'picture style is recorded' { (Lnk Picture).Description.Contains('icon=image') }
  Set-Content -Path "$T\notes.txt" -Value 'not a picture'
  Check 'refuse a missing picture' { (Run add Nope --icon "$T\missing.png") -ne 0 }
  Check 'refuse a file that is not a picture' { (Run add Nope --icon "$T\notes.txt") -ne 0 }
  Check 'a refused picture creates no launcher' { -not (Test-Path "$env:CMD_APPS_DIR\Claude Nope.lnk") }
  $before = IconOf Badge
  Check 'icon NAME --color' { (Run icon Badge --color 7A5AE0) -eq 0 }
  Check 'new colour is recorded' { (Lnk Badge).Description.Contains('color=7A5AE0') }
  Check 'icon was redrawn under a new name' { (IconOf Badge) -ne $before -and (Valid-Icon (IconOf Badge)) }
  Check 'old icon file is cleaned up' { -not (Test-Path $before) }
  Check 'icon NAME --icon letter' { (Run icon Badge --icon letter) -eq 0 }
  Check 'style changed to letter' { (Lnk Badge).Description.Contains('icon=letter') }
  Check 'refuse a colour for a picture icon' { (Run icon Picture --color 7A5AE0) -ne 0 }
  Check 'refuse icon with nothing to change' { (Run icon Badge) -ne 0 }
  Check 'refuse icon for a missing launcher' { (Run icon Nobody --color 7A5AE0) -ne 0 }
  $l = Lnk Picture; $l.Description = 'claude-multi-desktop launcher'; $l.Save()   # as an older launcher might be
  Check 'a launcher with no recorded style takes a new colour' { (Run icon Picture --color 2E9D6A) -eq 0 }

  # rename: the launcher gets a new name, the account folder stays
  Check 'rename Badge to Studio' { (Run rename Badge Studio) -eq 0 }
  Check 'old launcher name is gone' { -not (Test-Path "$env:CMD_APPS_DIR\Claude Badge.lnk") }
  Check 'renamed launcher keeps its account folder' { (Lnk Studio).Arguments -eq "--user-data-dir=`"$Support\Claude-Badge`"" }
  Check 'renamed launcher keeps its colour' { (Lnk Studio).Description.Contains('color=7A5AE0') }
  Check 'rename can change only the case' { (Run rename Studio studio) -eq 0 }
  Check 'case-only rename worked' { @(Get-ChildItem $env:CMD_APPS_DIR -Filter '*.lnk' | Where-Object { $_.Name -ceq 'Claude studio.lnk' }).Count -eq 1 }
  Check 'refuse renaming onto an existing launcher' { (Run rename studio Picture) -ne 0 }
  Check 'refuse renaming a launcher this tool did not make' { (Run rename Nobody Other2) -ne 0 }
  Check 'refuse a bad new name' { (Run rename studio 'a/b') -ne 0 }
  Check 'refuse adding a launcher for a folder a renamed launcher uses' { (Run add Badge) -ne 0 }
  Check 'list --names prints bare names' { (Run list --names) -eq 0 -and (Line '^studio$') }
  Run remove studio | Out-Null; Run remove Picture | Out-Null

  # doctor: a launcher whose claude.exe has moved, a lost icon, a folder whose launcher was removed
  Check 'doctor passes when nothing is wrong' { (Run doctor) -eq 0 }
  New-Item -ItemType Directory -Path "$T\Old" | Out-Null; Copy-Item $env:CLAUDE_APP "$T\Old\claude.exe"
  $env:CLAUDE_APP = "$T\Old\claude.exe"; Run add Moved | Out-Null; $env:CLAUDE_APP = "$T\Claude\claude.exe"
  Remove-Item "$T\Old" -Recurse -Force
  Check 'doctor finds a launcher whose claude.exe is gone' { (Run doctor) -ne 0 }
  Check 'list marks that launcher broken' { (Run list) -eq 0 -and (Line '^Claude Moved +broken') }
  Remove-Item (IconOf Moved)
  New-Item -ItemType Directory -Path "$Support\Claude-Old", "$Support\Claude-NativeHost" | Out-Null
  Check 'doctor --fix repairs them' { (Run doctor --fix) -eq 0 }
  $fixOut = $script:Out
  Check 'repaired launcher opens the claude.exe found now' { (Lnk Moved).TargetPath -eq $env:CLAUDE_APP }
  Check 'repaired launcher keeps its account folder' { (Lnk Moved).Arguments -eq "--user-data-dir=`"$Support\Claude-Moved`"" }
  Check 'lost icon is drawn again' { Valid-Icon (IconOf Moved) }
  Check 'doctor names a folder whose launcher was removed' { $fixOut.Contains('claude-multi-desktop add "Old"') }
  Check 'doctor does not offer a folder Claude uses itself' { -not $fixOut.Contains('NativeHost') }
  Check 'doctor passes after --fix' { (Run doctor) -eq 0 }
  Copy-Item "$env:CMD_APPS_DIR\Claude Moved.lnk" "$env:CMD_APPS_DIR\Claude Moved - Copy.lnk"   # what copying it in Explorer makes
  Check 'doctor finds two launchers for one account' { (Run doctor) -ne 0 }
  Remove-Item "$env:CMD_APPS_DIR\Claude Moved - Copy.lnk"; Run remove Moved | Out-Null
  Check 'refuse an unknown doctor option' { (Run doctor --frobnicate) -ne 0 }

  } else { Run add Work | Out-Null; Run add 'Client A' | Out-Null; Run add Main --default | Out-Null }
  if ($Part -ne 1) {

  # quit: the stand-in plays Claude in one account, then in several, then one that will not close
  $work = "$Support\Claude-Work"
  Start-Claude $work | Out-Null
  Check 'list shows an open account as open' { (Run list) -eq 0 -and (Line '^Claude Work +open') }
  Check 'a claude.exe outside Claude Desktop (like the Claude Code CLI) is ignored' {
    New-Item -ItemType Directory -Path "$T\cli" -Force | Out-Null; Copy-Item $env:CLAUDE_APP "$T\cli\claude.exe"
    $p = Start-Process "$T\cli\claude.exe" -PassThru; $script:stubs += $p.Id; Start-Sleep -Milliseconds 1200
    (Run list) -eq 0 -and -not (Line '^Claude Main +open')
  }
  Stop-StandIns
  Start-Claude $work | Out-Null
  Check 'quit Work' { (Run quit Work) -eq 0 -and (Has 'Quit     Claude Work') }
  Check 'Work is closed' { (Run list) -eq 0 -and -not (Line '^Claude Work +open') }
  Check 'quit says when an account is not open' { (Run quit Work) -eq 0 -and (Has 'Not open Claude Work') }
  Start-Claude $work | Out-Null
  Start-Claude "$Support\Claude-Client A" | Out-Null
  Start-Claude | Out-Null   # the default account, opened the normal way with no flag
  Check 'the default account opened the normal way shows as open' { (Run list) -eq 0 -and (Line '^Claude Main +open') }
  Check 'quit --all' { (Run quit --all) -eq 0 }
  Check 'every account is closed' { (Run list) -eq 0 -and -not (Line ' open ') }
  Check 'quit --all with nothing open says so' { (Run quit --all) -eq 0 -and (Has 'No Claude window was open') }
  $env:TRAY = '1'; Start-Claude $work | Out-Null; Remove-Item Env:TRAY
  Check 'quit ends an account that went to the tray' { (Run quit Work) -eq 0 -and (Has 'Quit     Claude Work (its window closed') }
  Check 'the tray account is closed' { (Run list) -eq 0 -and -not (Line '^Claude Work +open') }
  Check 'refuse quit with no name' { (Run quit) -ne 0 }
  Check 'refuse quit for a missing launcher' { (Run quit Nobody) -ne 0 }
  $env:STUBBORN = '1'; Start-Claude $work | Out-Null; Remove-Item Env:STUBBORN
  $env:CMD_QUIT_WAIT = '1'
  Check 'quit reports a window that does not close' { (Run quit Work) -ne 0 -and (Has 'Running  Claude Work: still open after 1s') }
  New-Item -ItemType Directory -Path $work -Force | Out-Null
  Check 'never delete the folder of an open account' { (Run remove Work --delete-data --yes) -ne 0 }
  Check 'folder and launcher of the open account survive' { (Test-Path $work) -and (Test-Path "$env:CMD_APPS_DIR\Claude Work.lnk") }
  Check 'quit --force ends a window that does not close' { (Run quit Work --force) -eq 0 -and (Has 'Forced   Claude Work') }
  Check 'forced account is closed' { (Run list) -eq 0 -and -not (Line '^Claude Work +open') }
  Remove-Item Env:CMD_QUIT_WAIT
  Stop-StandIns

  # remove
  Check 'remove keeps the account folder by default' { (Run remove Work) -eq 0 }
  Check 'account folder still there' { Test-Path $work }
  Check 'launcher gone' { -not (Test-Path "$env:CMD_APPS_DIR\Claude Work.lnk") }
  Run add Work | Out-Null
  Check 'declining --delete-data deletes nothing' { $ErrorActionPreference = 'Continue'; ('no' | & $Shell -NoProfile -ExecutionPolicy Bypass -File $Tool remove Work --delete-data 2>&1) | Out-Null; $LASTEXITCODE -ne 0 -and (Test-Path $work) -and (Test-Path "$env:CMD_APPS_DIR\Claude Work.lnk") }
  Check 'remove --delete-data --yes deletes the folder' { (Run remove Work --delete-data --yes) -eq 0 }
  Check 'account folder deleted' { -not (Test-Path $work) }
  New-Item -ItemType Directory -Path "$Support\Claude" -Force | Out-Null
  Check 'never delete the default account folder' { (Run remove Main --delete-data --yes) -ne 0 }
  Check 'default folder survives' { Test-Path "$Support\Claude" }
  $l = Lnk Other; $l.TargetPath = $env:CLAUDE_APP; $l.Save()   # a shortcut someone else made
  Check 'never remove a launcher this tool did not make' { (Run remove Other) -ne 0 }
  Check 'foreign launcher survives' { Test-Path "$env:CMD_APPS_DIR\Claude Other.lnk" }

  # peers: two live sessions (this test's process and a stand-in) recorded by two different accounts
  $sess = "$env:CLAUDE_CONFIG_DIR\sessions"
  New-Item -ItemType Directory -Force -Path $sess, "$Support\Claude\claude-code-sessions", "$Support\Claude-Personal\claude-code-sessions" | Out-Null
  $other = (Start-Claude "$T\peer-dir").Id
  Set-Content "$sess\$PID.json" ('{"pid":' + $PID + ',"hostSessionId":"local_aaa111","status":"idle","name":"paper review"}')
  Set-Content "$sess\$other.json" ('{"pid":' + $other + ',"hostSessionId":"local_bbb222","status":"busy","name":"trip planning","extra":null}')
  Set-Content "$sess\999999.json" '{"pid":999999,"hostSessionId":"local_ccc333","status":"idle","name":"long gone"}'
  Set-Content "$Support\Claude\claude-code-sessions\a.json" '{"sessionId":"aaa111"}'
  Set-Content "$Support\Claude-Personal\claude-code-sessions\b.json" '{"sessionId":"bbb222"}'
  Check 'peers runs' { (Run peers) -eq 0 }
  $peersOut = $script:Out
  Check 'peers maps a session to the default account' { $peersOut -match '(?m)^default +idle +paper review' }
  Check 'peers maps a session to the Personal account' { $peersOut -match '(?m)^Personal +busy +trip planning' }
  Check 'peers skips sessions whose process has ended' { -not $peersOut.Contains('long gone') }
  Stop-StandIns

  # the .cmd shim passes arguments with spaces through
  $old = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
  $o = & $Shim add 'Shim Test' 2>&1; $code = $LASTEXITCODE
  $script:Out = ($o | ForEach-Object { "$_" }) -join "`n"
  Check 'the .cmd shim runs the tool with a quoted name' { $code -eq 0 -and (Test-Path "$env:CMD_APPS_DIR\Claude Shim Test.lnk") }
  $o = & $Shim frobnicate 2>&1; $code = $LASTEXITCODE; $ErrorActionPreference = $old
  Check 'the .cmd shim passes the exit code on' { $code -ne 0 }
  }
} finally {
  Stop-StandIns
  Remove-Item -LiteralPath $T -Recurse -Force -ErrorAction SilentlyContinue
}

Write-Host ''
Write-Host "$script:pass passed, $script:fail failed"
if ($script:fail -ne 0) { exit 1 }
exit 0   # explicit: CI's PowerShell wrapper would otherwise exit with the last native command's code
