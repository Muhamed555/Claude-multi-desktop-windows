# Runs every test on Windows PowerShell 5.1 and PowerShell 7 at the same time; each part has its own throwaway profile.
$parts = @{ File = 'test.ps1'; Part = 1 }, @{ File = 'test.ps1'; Part = 2 }, @{ File = 'test-packaged.ps1'; Part = 0 }
$shells = @('powershell.exe'); if (Get-Command pwsh -ErrorAction SilentlyContinue) { $shells += 'pwsh' } else { Write-Host 'PowerShell 7 is not installed; testing 5.1 only' }
$jobs = foreach ($s in $shells) { foreach ($p in $parts) {
  Start-Job -Name "$($p.File) part $($p.Part) on $s" -ArgumentList $PSScriptRoot, $p.File, $p.Part, $s -ScriptBlock {
    param($dir, $file, $part, $shell)
    $env:CMD_TEST_SHELL = $shell
    $a = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "$dir\$file"); if ($part) { $a += '-Part', $part }
    & powershell.exe @a 2>&1 | ForEach-Object { "$_" }
    "exit=$LASTEXITCODE"
  }
} }
$bad = 0
foreach ($j in $jobs) {
  $out = @(Receive-Job -Job $j -Wait -AutoRemoveJob)
  $ok = $out.Count -and $out[-1] -eq 'exit=0'
  Write-Host "$(if ($ok) { 'PASS' } else { $bad++; 'FAIL' })  $($j.Name): $($out | Where-Object { $_ -match '^\d+ passed' })"
  if (-not $ok) { $out | Where-Object { $_ -notmatch '^\s+ok ' } | ForEach-Object { Write-Host "      $_" } }
}
if ($bad) { exit 1 }
exit 0
