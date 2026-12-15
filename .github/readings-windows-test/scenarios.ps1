$ErrorActionPreference = 'Stop'
$root = (Get-Location).Path
$node = (Get-Command node).Source
[Environment]::SetEnvironmentVariable('NODE_EXE', $node, 'Machine'); $env:NODE_EXE = $node
New-Item -ItemType Directory -Force out\admin, out\standard | Out-Null

# a throwaway local account in Users only; its password is random and never printed
$user = 'drstandard'
$pw = 'A1!' + [guid]::NewGuid().ToString('N')
$sec = ConvertTo-SecureString $pw -AsPlainText -Force
New-LocalUser -Name $user -Password $sec | Out-Null
Add-LocalGroupMember -SID 'S-1-5-32-545' -Member $user -ErrorAction SilentlyContinue
$cred = New-Object System.Management.Automation.PSCredential("$env:COMPUTERNAME\$user", $sec)
icacls $root /grant "${user}:(OI)(CI)RX" /Q | Out-Null
icacls "$root\out\standard" /grant "${user}:(OI)(CI)M" /Q | Out-Null

# what Windows itself says, read as admin
$csp = Get-CimInstance Win32_ComputerSystemProduct
$os = Get-CimInstance Win32_OperatingSystem
@{ serial = [string]$csp.IdentifyingNumber; biosSerial = [string](Get-CimInstance Win32_BIOS).SerialNumber
   productId = [string]$os.SerialNumber; model = [string]$csp.Version; caption = [string]$os.Caption
   version = [string]$os.Version } | ConvertTo-Json | Out-File -Encoding utf8 out\truth.json

$cmd = "$root\.github\readings-windows-test\run-set.cmd"
function RunSet($scenario) {
  & cmd /c "`"$cmd`" admin $scenario"
  $p = Start-Process cmd -ArgumentList "/c `"`"$cmd`" standard $scenario`"" -Credential $cred -LoadUserProfile -WorkingDirectory $root -WindowStyle Hidden -PassThru
  if (-not $p.WaitForExit(600000)) { $p.Kill(); throw "standard user run timed out: $scenario" }
  if (-not (Test-Path "out\standard\$scenario.done")) { Write-Host "standard user run did not finish: $scenario (exit $($p.ExitCode))" }
}

RunSet 'as-is'

# an inactivity limit, as Intune or Group Policy sets it
$sys = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'
New-ItemProperty $sys -Name InactivityTimeoutSecs -Value 600 -PropertyType DWord -Force | Out-Null
RunSet 'inactivity-600'

# Constrained Language Mode, as WDAC/AppLocker enforce on managed PCs
[Environment]::SetEnvironmentVariable('__PSLockdownPolicy', '4', 'Machine'); $env:__PSLockdownPolicy = '4'
RunSet 'constrained'
[Environment]::SetEnvironmentVariable('__PSLockdownPolicy', $null, 'Machine'); Remove-Item Env:__PSLockdownPolicy
