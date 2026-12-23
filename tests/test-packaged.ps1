# Tests for the packaged (MSIX) Claude Desktop, which starts through the claude-desktop.exe alias and runs from a
# WindowsApps folder. Same rules as test.ps1: a throwaway profile and a stand-in, never the real Claude.
# Run with Windows PowerShell 5.1; CMD_TEST_SHELL=pwsh runs the tool with PowerShell 7.
$ErrorActionPreference = 'Stop'
$Tool = Join-Path (Split-Path -Parent $PSScriptRoot) 'claude-multi-desktop.ps1'
$Shell = if ($env:CMD_TEST_SHELL) { $env:CMD_TEST_SHELL } else { 'powershell.exe' }
$base = if ($env:CMD_TEST_TMP) { $env:CMD_TEST_TMP } elseif ($env:RUNNER_TEMP) { $env:RUNNER_TEMP } else { [IO.Path]::GetTempPath() }
$T = Join-Path $base ('cmd-test-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
$env:APPDATA = "$T\roaming"; $env:LOCALAPPDATA = "$T\local"; $env:USERPROFILE = "$T\home"
$env:CMD_APPS_DIR = "$T\apps"; $env:CLAUDE_CONFIG_DIR = "$T\home\.claude"; $env:CLAUDE_APP = ''
$env:CMD_PACKAGE_DIR = "$T\WindowsApps"   # without this, quit could reach the real Claude on this PC
$Family = 'Claude_pzs8sxrjxfjjc'
$Alias = "$T\local\Microsoft\WindowsApps\claude-desktop.exe"
$Exe = "$T\WindowsApps\Claude_1.2.3.0_x64__pzs8sxrjxfjjc\app\claude.exe"
$Default = "$T\local\Claude-Data\$Family"
$Root = "$T\home\.claude-multi-desktop"
$Cache = "$T\local\Packages\$Family\LocalCache\Roaming"
New-Item -ItemType Directory -Path (Split-Path $Alias), (Split-Path $Exe), $env:APPDATA, $env:CLAUDE_CONFIG_DIR, $Default | Out-Null
Add-Type -OutputAssembly $Exe -OutputType WindowsApplication -ReferencedAssemblies System.Windows.Forms -TypeDefinition @'
using System; using System.Windows.Forms;
public static class StandInPackaged { [STAThread] public static void Main() { Application.Run(new Form { Text = "Stand-in Claude", Width = 360, Height = 140 }); } }
'@
Copy-Item $Exe $Alias

$script:stubs = @(); $script:pass = 0; $script:fail = 0; $script:Out = ''
function Start-Claude([string]$dir) {
  $a = @{ FilePath = $Exe; PassThru = $true }; if ($dir) { $a.ArgumentList = "--user-data-dir=`"$dir`"" }
  $script:stubs += (Start-Process @a).Id; Start-Sleep -Milliseconds 1200
}
function Run {
  $ErrorActionPreference = 'Continue'
  $script:Out = (& $Shell -NoProfile -ExecutionPolicy Bypass -File $Tool @args 2>&1 | ForEach-Object { "$_" }) -join "`n"
  $LASTEXITCODE
}
function Check([string]$name, [scriptblock]$b) {
  $r = $false; try { $r = [bool](& $b) } catch { $script:Out = "$_" }
  if ($r) { $script:pass++; Write-Host "  ok    $name" } else { $script:fail++; Write-Host "  FAIL  $name`n$script:Out" }
}
function Lnk([string]$n) { (New-Object -ComObject WScript.Shell).CreateShortcut("$env:CMD_APPS_DIR\Claude $n.lnk") }
function Line([string]$re) { [bool](($script:Out -split "`n") -match $re) }

try {
  Write-Host "packaged Claude tests (tool runs in $Shell)"
  Check 'add finds the packaged Claude' { (Run add Work) -eq 0 }
  Check 'launcher opens the alias, which survives updates' { (Lnk Work).TargetPath -eq $Alias }
  Check 'a new account is kept outside AppData' { (Lnk Work).Arguments -eq "--user-data-dir=`"$Root\Claude-Work`"" -and (Test-Path $Root) }
  Check 'add the default account' { (Run add Main --default) -eq 0 -and (Lnk Main).Arguments -eq '' }
  Check 'refuse a second launcher for the default account' { (Run add Main2 --default) -ne 0 }
  Check 'list shows where the default account really is' { (Run list) -eq 0 -and $script:Out.Contains("%LOCALAPPDATA%\Claude-Data\$Family") }
  if (Line ' open ') { throw 'an account shows as open before the stand-in started: the real Claude is visible, stopping' }

  Start-Claude "$Root\Claude-Work"
  Check 'the packaged account shows as open' { (Run list) -eq 0 -and (Line '^Claude Work +open') -and -not (Line '^Claude Main +open') }
  New-Item -ItemType Directory -Path "$Root\Claude-Work" -Force | Out-Null
  Check 'never delete the folder of an open account' { (Run remove Work --delete-data --yes) -ne 0 -and (Test-Path "$Root\Claude-Work") }
  Start-Claude
  Check 'the default account shows as open' { (Run list) -eq 0 -and (Line '^Claude Main +open') }
  Check 'quit closes only the named account' { (Run quit Work) -eq 0 -and (Run list) -eq 0 -and (Line '^Claude Main +open') -and -not (Line '^Claude Work +open') }
  Check 'quit --all closes the rest' { (Run quit --all) -eq 0 -and (Run list) -eq 0 -and -not (Line ' open ') }

  # launchers made by 0.1.0, from before Claude became a package
  $l = Lnk Legacy; $l.TargetPath = "$T\local\AnthropicClaude\claude.exe"; $l.Arguments = "--user-data-dir=`"$T\roaming\Claude-Legacy`""
  $l.Description = 'claude-multi-desktop launcher | icon=letter | color=3B6FD8'; $l.Save()
  Run remove Main | Out-Null
  $l = Lnk Main; $l.TargetPath = $Alias; $l.Arguments = "--user-data-dir=`"$T\roaming\Claude`""
  $l.Description = 'claude-multi-desktop launcher | icon=letter | color=3B6FD8'; $l.Save()
  Check 'doctor finds both old launchers' { (Run doctor) -ne 0 -and (Line 'PROBLEM Claude Main') -and (Line 'PROBLEM Claude Legacy') }
  Check 'doctor --fix repairs them' { (Run doctor --fix) -eq 0 }
  Check 'the old default launcher now lets Claude pick its folder' { (Lnk Main).Arguments -eq '' }
  Check 'the old account launcher opens the alias and keeps its folder' { (Lnk Legacy).TargetPath -eq $Alias -and (Lnk Legacy).Arguments.Contains('roaming\Claude-Legacy') }
  New-Item -ItemType Directory -Path "$T\roaming\Claude-Legacy", "$Cache\Claude-Legacy" | Out-Null
  Check 'delete-data also deletes the copy inside the package' { (Run remove Legacy --delete-data --yes) -eq 0 -and -not (Test-Path "$T\roaming\Claude-Legacy") -and -not (Test-Path "$Cache\Claude-Legacy") }
  Check 'never delete the default account folder' { (Run remove Main --delete-data --yes) -ne 0 -and (Test-Path $Default) }
  Check 'removing a launcher keeps the account' { (Run remove Work) -eq 0 -and (Test-Path "$Root\Claude-Work") }
  Check 'doctor names the folder left behind' { (Run doctor) -eq 0 -and $script:Out.Contains('add "Work"') }

  New-Item -ItemType Directory -Path "$env:CLAUDE_CONFIG_DIR\sessions", "$Default\claude-code-sessions", "$Root\Claude-Work\claude-code-sessions" | Out-Null
  Set-Content "$env:CLAUDE_CONFIG_DIR\sessions\$PID.json" '{"hostSessionId":"local_aaa111","status":"idle","name":"one"}'
  Set-Content "$Default\claude-code-sessions\a.json" '{"sessionId":"aaa111"}'
  Check 'peers finds a session of the default account' { (Run peers) -eq 0 -and (Line '^default +idle +one') }
  Set-Content "$env:CLAUDE_CONFIG_DIR\sessions\$PID.json" '{"hostSessionId":"local_bbb222","status":"idle","name":"two"}'
  Set-Content "$Root\Claude-Work\claude-code-sessions\b.json" '{"sessionId":"bbb222"}'
  Check 'peers finds a session of another account' { (Run peers) -eq 0 -and (Line '^Work +idle +two') }
} finally {
  foreach ($i in $script:stubs) { Stop-Process -Id $i -Force -ErrorAction SilentlyContinue }
  Remove-Item -LiteralPath $T -Recurse -Force -ErrorAction SilentlyContinue
}
Write-Host "`n$script:pass passed, $script:fail failed"
if ($script:fail) { exit 1 }
exit 0
