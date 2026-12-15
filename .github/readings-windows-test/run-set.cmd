@echo off
rem run-set.cmd <who> <scenario>: one scan per version, then #119 again with the shared PowerShell run off
cd /d "%~dp0..\.."
set "OUT=out\%1"
set "PRE=%OUT%\%2"
(echo USERNAME=%USERNAME% & echo USERDOMAIN=%USERDOMAIN% & echo USERPROFILE=%USERPROFILE% & whoami /groups) > "%PRE%.who.txt" 2>&1
powershell -NoProfile -NonInteractive -Command "$ExecutionContext.SessionState.LanguageMode" > "%PRE%.lang.txt" 2>&1
for %%t in (v408 base pr) do "%NODE_EXE%" .github\readings-windows-test\scan.js _t\%%t > "%PRE%.%%t.json" 2> "%PRE%.%%t.err"
set FORCE_SH=1
"%NODE_EXE%" .github\readings-windows-test\scan.js _t\pr > "%PRE%.pr-sh.json" 2> "%PRE%.pr-sh.err"
echo done > "%PRE%.done"
