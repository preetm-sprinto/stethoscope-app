@echo off
rem run-set.cmd <who> <scenario>: one scan per version, then #119 again with the shared PowerShell run off
cd /d "%~dp0..\.."
set "OUT=out\%1"
set "PRE=%OUT%\%2"
(echo USERNAME=%USERNAME% & echo USERDOMAIN=%USERDOMAIN% & echo USERPROFILE=%USERPROFILE% & whoami /groups) > "%PRE%.who.txt" 2>&1
powershell -NoProfile -NonInteractive -Command "$ExecutionContext.SessionState.LanguageMode" > "%PRE%.lang.txt" 2>&1
for %%t in (v408 base pr) do "%NODE_EXE%" .github\readings-windows-test\scan.js _t\%%t > "%PRE%.%%t.json" 2> "%PRE%.%%t.err"
powershell -NoProfile -NonInteractive -Command "Get-CimInstance -Namespace root -ClassName __Namespace | Where-Object { $_.Name -like 'Security*' } | ForEach-Object { $_.Name }" > "%PRE%.av.txt" 2>&1
powershell -NoProfile -NonInteractive "Get-CimInstance -Namespace root/SecurityCenter2 -ClassName AntiVirusProduct" >> "%PRE%.av.txt" 2>&1
echo real query exit %ERRORLEVEL% >> "%PRE%.av.txt"
powershell -NoProfile -NonInteractive "Get-CimInstance -Namespace root/NoSuchNamespace -ClassName AntiVirusProduct" > nul 2>&1
echo missing namespace exit %ERRORLEVEL% >> "%PRE%.av.txt"
set FORCE_SH=1
"%NODE_EXE%" .github\readings-windows-test\scan.js _t\pr > "%PRE%.pr-sh.json" 2> "%PRE%.pr-sh.err"
echo done > "%PRE%.done"
