# Sets this (throwaway) runner up for one screen-lock scenario at a time and
# runs compare.js for each. Changes machine settings: run it on a CI runner
# only, never on your own PC.
$ErrorActionPreference = 'Stop'
$compare = Join-Path $PSScriptRoot 'compare.js'
$limit = 900
$script:failures = 0

$sys = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'
$desk = 'HKCU:\Control Panel\Desktop'
$deskPolicy = 'HKCU:\Software\Policies\Microsoft\Windows\Control Panel\Desktop'
$powerPolicy = 'HKLM:\SOFTWARE\Policies\Microsoft\Power\PowerSettings'
$saver = "$env:SystemRoot\system32\scrnsave.scr"
$CONSOLELOCK = '0e796bdb-100d-47d6-a2d5-f7d2daa51f51'
$STANDBYIDLE = '29f6c1db-86da-48c5-9fdb-f2b67b1f44da'

function Set-Reg($path, $name, $value, $type) {
  if (-not (Test-Path $path)) { New-Item -Path $path -Force | Out-Null }
  New-ItemProperty -Path $path -Name $name -Value $value -PropertyType $type -Force | Out-Null
}
function Remove-Key($path) { if (Test-Path $path) { Remove-Item -Path $path -Recurse -Force } }
function Remove-Val($path, $name) { Remove-ItemProperty -Path $path -Name $name -ErrorAction SilentlyContinue }
function Pcfg {
  & powercfg.exe @args
  if ($LASTEXITCODE -ne 0) { throw "powercfg $args exited $LASTEXITCODE" }
}

function UserSaver($active, $secure, $timeout, $exe) {
  Set-Reg $desk 'ScreenSaveActive' $active String
  Set-Reg $desk 'ScreenSaverIsSecure' $secure String
  Set-Reg $desk 'ScreenSaveTimeOut' $timeout String
  if ($exe) { Set-Reg $desk 'SCRNSAVE.EXE' $exe String } else { Remove-Val $desk 'SCRNSAVE.EXE' }
}

function SignInOnWake($ac, $dc) {
  Pcfg /setacvalueindex SCHEME_CURRENT SUB_NONE CONSOLELOCK $ac
  Pcfg /setdcvalueindex SCHEME_CURRENT SUB_NONE CONSOLELOCK $dc
  Pcfg /setactive SCHEME_CURRENT
}

function Reset {
  Remove-Val $sys 'InactivityTimeoutSecs'
  Remove-Key $deskPolicy
  Remove-Key $powerPolicy
  UserSaver '0' '0' '900' $null
  Pcfg /change standby-timeout-ac 0
  Pcfg /change standby-timeout-dc 0
  Pcfg /change monitor-timeout-ac 0
  Pcfg /change monitor-timeout-dc 0
  SignInOnWake 0 0
}

function Scenario($name, $expected, [scriptblock]$setup, [switch]$constrained) {
  Write-Host ''
  Write-Host "=== $name (expected $expected)"
  try {
    Reset
    & $setup
  } catch {
    Write-Host "setup failed: $($_.Exception.Message)"
    Add-Content $env:GITHUB_STEP_SUMMARY "| $name | setup failed: $($_.Exception.Message) | | | | **SETUP** |"
    $script:failures++
    return
  }
  # makes every new powershell.exe run in Constrained Language Mode, as on
  # WDAC/AppLocker-managed PCs. PowerShell reads it from the machine
  # environment, not from the parent process.
  if ($constrained) {
    [Environment]::SetEnvironmentVariable('__PSLockdownPolicy', '4', 'Machine')
    $mode = & powershell.exe -NoProfile -Command '$ExecutionContext.SessionState.LanguageMode'
    Write-Host "child PowerShell language mode: $mode"
    if ("$mode".Trim() -ne 'ConstrainedLanguage') {
      [Environment]::SetEnvironmentVariable('__PSLockdownPolicy', $null, 'Machine')
      Add-Content $env:GITHUB_STEP_SUMMARY "| $name | could not force Constrained Language ($mode) | | | | **SETUP** |"
      $script:failures++
      return
    }
  }
  try {
    & node $compare $name $expected $limit
    if ($LASTEXITCODE -ne 0) { $script:failures++ }
  } finally {
    if ($constrained) { [Environment]::SetEnvironmentVariable('__PSLockdownPolicy', $null, 'Machine') }
  }
}

Add-Content $env:GITHUB_STEP_SUMMARY @"

### Scenarios (policy limit ${limit}s)
Each cell: screenLockDelay / screenLock / screenIdle. "parts" is the PR's inactivity / screen saver / power lock time.

| scenario | expected | before (dev) | after (PR) | parts | result |
|---|---|---|---|---|---|
"@

Scenario 'nothing-set' -1 { }
Scenario 'inactivity-600' 600 { Set-Reg $sys 'InactivityTimeoutSecs' 600 DWord }
Scenario 'inactivity-1800' 1800 { Set-Reg $sys 'InactivityTimeoutSecs' 1800 DWord }
Scenario 'saver-secure-300' 300 { UserSaver '1' '1' '300' $saver }
Scenario 'saver-none-selected' -1 { UserSaver '1' '1' '300' $null }
Scenario 'saver-no-password' -1 { UserSaver '1' '0' '300' $saver }
Scenario 'gpo-saver-600-over-user-1800' 600 {
  UserSaver '1' '1' '1800' $saver
  Set-Reg $deskPolicy 'ScreenSaveActive' '1' String
  Set-Reg $deskPolicy 'ScreenSaverIsSecure' '1' String
  Set-Reg $deskPolicy 'ScreenSaveTimeOut' '600' String
  Set-Reg $deskPolicy 'SCRNSAVE.EXE' 'scrnsave.scr' String
}
Scenario 'gpo-saver-off-over-user-300' -1 {
  UserSaver '1' '1' '300' $saver
  Set-Reg $deskPolicy 'ScreenSaveActive' '0' String
}
Scenario 'sleep-600-sign-in-on' 'sleep:600' {
  Pcfg /change standby-timeout-ac 10
  SignInOnWake 1 1
}
Scenario 'sleep-600-sign-in-off' -1 { PowerCfg /change standby-timeout-ac 10 }
Scenario 'gpo-sleep-600-sign-in-on' 'sleep:600' {
  Set-Reg "$powerPolicy\$STANDBYIDLE" 'ACSettingIndex' 600 DWord
  Set-Reg "$powerPolicy\$CONSOLELOCK" 'ACSettingIndex' 1 DWord
}
Scenario 'display-off-300-sign-in-on' 's0:300' {
  Pcfg /change monitor-timeout-ac 5
  SignInOnWake 1 1
}
Scenario 'shortest-wins' 300 {
  Set-Reg $sys 'InactivityTimeoutSecs' 1200 DWord
  UserSaver '1' '1' '300' $saver
}
Scenario 'saver-secure-300-constrained' 300 { UserSaver '1' '1' '300' $saver } -constrained

Reset
Write-Host ''
Write-Host "wrong answers: $script:failures"
if ($script:failures -gt 0) { exit 1 }
