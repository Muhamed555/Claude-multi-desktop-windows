# Privacy check: reads the scripts users run and lists every command, .NET type, object and program in them. Anything that
# is not on the short lists below fails, so network access or reading a sign-in cannot be added without changing this file.
# It reads code only: nothing is run. It cannot judge Claude Desktop itself, or files changed after download.
$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent $PSScriptRoot

$Commands = 'Add-Member', 'Add-Type', 'cmd.exe', 'ConvertFrom-Json', 'Copy-Item', 'ForEach-Object', 'Get-AppxPackage', 'Get-ChildItem',
  'Get-CimInstance', 'Get-Date', 'Get-Process', 'Join-Path', 'Move-Item', 'New-Item', 'New-Object', 'Out-Null', 'Read-Host',
  'Remove-Item', 'Resolve-Path', 'Select-Object', 'Select-String', 'Set-StrictMode', 'Sort-Object', 'Split-Path', 'Start-Process',
  'Start-Sleep', 'Stop-Process', 'Test-Path', 'Unblock-File', 'Where-Object', 'Write-Output'
$Types = 'BitConverter', 'CmdShellIcon', 'Console', 'Convert', 'Environment', 'IntPtr', 'IO.File', 'IO.Path', 'Math', 'StringComparison',
  'System.Drawing.*', 'Text.Encoding', 'type'
$Objects = 'WScript.Shell', 'IO.BinaryWriter', 'IO.MemoryStream', 'PSObject', 'Security.Cryptography.SHA1Managed', 'System.Drawing.*'
$Exact = @{   # commands whose arguments matter: only these exact lines
  'cmd.exe' = '& cmd.exe /c "taskkill /PID $p >nul 2>&1"'
  'Start-Process' = 'Start-Process -FilePath $lnk'
}
$Secrets = 'Cookies|Local State|Local Storage|Login Data|config\.json|credential|password|api.?key|oauth|token'

function Listed([string]$x, $list) { [bool]@($list | Where-Object { $x -like $_ }).Count }
function Get-Findings([string]$code) {
  $errs = $null; $ast = [Management.Automation.Language.Parser]::ParseInput($code, [ref]$null, [ref]$errs)
  if ($errs) { return 'does not parse' }
  $own = @($ast.FindAll({ $args[0] -is [Management.Automation.Language.FunctionDefinitionAst] }, $true) | ForEach-Object { $_.Name })
  foreach ($c in $ast.FindAll({ $args[0] -is [Management.Automation.Language.CommandAst] }, $true)) {
    $n = $c.GetCommandName(); $text = $c.Extent.Text
    if (-not $n) { if ($text -notlike '& $clean *') { "runs a command chosen at run time: $text" }; continue }
    if ($own -contains $n) { continue }
    if (-not (Listed $n $Commands)) { "command: $text"; continue }
    if ($Exact.ContainsKey($n) -and $text -ne $Exact[$n]) { "command: $text" }
    if ($n -eq 'New-Object') {
      $o = $c.CommandElements | Select-Object -Skip 1 | Where-Object { $_ -isnot [Management.Automation.Language.CommandParameterAst] } | Select-Object -First 1
      if (-not (Listed $o.Extent.Text $Objects)) { "object: $text" }
    }
  }
  foreach ($t in $ast.FindAll({ $args[0] -is [Management.Automation.Language.TypeExpressionAst] }, $true)) {
    if (-not (Listed $t.TypeName.FullName $Types)) { "type: $($t.TypeName.FullName)" }
  }
  foreach ($m in [regex]::Matches($code, 'DllImport\("([^"]+)"')) { if ($m.Groups[1].Value -ne 'shell32.dll') { "Windows library: $($m.Value)" } }
  foreach ($m in [regex]::Matches($code, 'https?://[^\s''")]+')) { if ($m.Value -ne 'https://github.com/jackson-cmd/claude-multi-desktop') { "address: $($m.Value)" } }
  foreach ($m in [regex]::Matches($code, $Secrets, 'IgnoreCase')) { "names sign-in data: $($m.Value)" }
}

$bad = 0
# The check has to notice what it is for.
foreach ($evil in 'Invoke-WebRequest x', '[Net.Sockets.TcpClient]::new()', 'New-Object Net.WebClient', 'curl.exe x', '& $anything', 'iex $x',
  'New-Object -ComObject MSXML2.XMLHTTP', 'Start-Process $url', '& cmd.exe /c "curl x"', '$f = "Network\Cookies"', '$u = "https://example.com"') {
  if (-not @(Get-Findings $evil).Count) { $bad++; Write-Host "  FAIL  the check misses: $evil" }
}
foreach ($f in 'claude-multi-desktop.ps1', 'install.ps1') {
  $found = @(Get-Findings ([IO.File]::ReadAllText((Join-Path $Root $f))))
  if ($found.Count) { $bad++; Write-Host "  FAIL  $f"; $found | ForEach-Object { Write-Host "          $_" } }
  else { Write-Host "  ok    ${f}: no network access, no sign-in data, nothing outside the approved list" }
}
if ($bad) { exit 1 }
exit 0
