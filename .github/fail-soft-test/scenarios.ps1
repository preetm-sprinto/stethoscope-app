# One scan per tree per scenario; each result is one JSON line in out\results.tsv
$ErrorActionPreference = 'Continue'
$root = (Get-Location).Path
$env:DEBUG_KMD = 'bitlocker'
Get-ChildItem _t\pr\bitlocker-status | Select-Object Name, Length | Format-Table | Out-String | Write-Host
$results = Join-Path $root 'out\results.tsv'
$os = Get-CimInstance Win32_OperatingSystem
"- $($os.Caption) $($os.Version)" | Out-File -Append -Encoding utf8 $env:GITHUB_STEP_SUMMARY

function Scan($scenario) {
  foreach ($t in 'base', 'pr') {
    $json = node .github\fail-soft-test\scan.js "_t\$t" 2>$null | Select-Object -Last 1
    "$scenario`t$t`t$json" | Out-File -Append -Encoding utf8 $results
  }
}

# 1. as the runner is: Windows Server has no root/SecurityCenter2
Scan 'as-is'

# 2. bitlocker-status.exe missing from the install
# every copy, including the checkout's own: the reader found that one before
$exes = @('bitlocker-status\bitlocker-status.exe', '_t\base\bitlocker-status\bitlocker-status.exe', '_t\pr\bitlocker-status\bitlocker-status.exe')
foreach ($e in $exes) { Rename-Item $e 'bitlocker-status.exe.off' }
Get-ChildItem -Recurse -Filter bitlocker-status.exe -ErrorAction SilentlyContinue | ForEach-Object { "still present: $($_.FullName)" } | Write-Host
Get-ChildItem _t\pr\bitlocker-status | Select-Object Name | Format-Table | Out-String | Write-Host
Scan 'no-bitlocker-status'
foreach ($e in $exes) { Rename-Item "$e.off" 'bitlocker-status.exe' }

# 3. powershell not on PATH (it is also what the batched reads run)
$savedPath = $env:PATH
$env:PATH = ($env:PATH -split ';' | Where-Object { $_ -notmatch 'WindowsPowerShell|PowerShell\\7' }) -join ';'
Scan 'no-powershell'
$env:PATH = $savedPath

# 4. Constrained Language Mode, as some company policies set it
[Environment]::SetEnvironmentVariable('__PSLockdownPolicy', '4', 'Machine')
$env:__PSLockdownPolicy = '4'
try {
  Scan 'constrained-language'
  # BitLocker falls back to bitlocker-status.exe under Constrained Language; now make that fail too
  foreach ($e in $exes) { Rename-Item $e 'bitlocker-status.exe.off' }
  Scan 'constrained-no-bitlocker-exe'
  foreach ($e in $exes) { Rename-Item "$e.off" 'bitlocker-status.exe' }
} finally {
  [Environment]::SetEnvironmentVariable('__PSLockdownPolicy', $null, 'Machine')
  Remove-Item Env:__PSLockdownPolicy -ErrorAction SilentlyContinue
}

# summary table
"| scenario | tree | outcome | os | disk | lock | av | deviceId | unreadable |" | Out-File -Append -Encoding utf8 $env:GITHUB_STEP_SUMMARY
"|---|---|---|---|---|---|---|---|---|" | Out-File -Append -Encoding utf8 $env:GITHUB_STEP_SUMMARY
Get-Content $results | ForEach-Object {
  $parts = $_ -split "`t", 3
  try { $r = $parts[2] | ConvertFrom-Json } catch { $r = $null }
  if (-not $r) { "| $($parts[0]) | $($parts[1]) | no output | | | | | | |"; return }
  $v = $r.validate; $d = $r.device
  $un = ($r.unreadable | ForEach-Object { "$($_.check): $($_.reason)" }) -join '; '
  $id = if ($d.deviceId) { 'yes' } else { "$($d.deviceId)" }
  "| $($parts[0]) | $($parts[1]) | $($r.outcome) | $($v.osVersion) | $($v.diskEncryption) | $($v.screenLock)/$($v.screenIdle) | $($v.antivirus) | $id | $un |"
} | Out-File -Append -Encoding utf8 $env:GITHUB_STEP_SUMMARY
Get-Content $results
