@echo off
setlocal enabledelayedexpansion
set "F=C:\AITOY\_tmp\_eat_test.txt"
REM --- inline PowerShell read of the LAST field, inside for /f backticks ---
for %%T in (a1 a2 a3 a4 zz) do (
    set "P_BGM="
    for /f "usebackq tokens=*" %%b in (`powershell -NoProfile -Command "$l=(Get-Content -LiteralPath '%F%' -Encoding UTF8 | Where-Object { $_ -like '%%T|*' } | Select-Object -First 1); $f=$l -split '\|'; if ($f.Count -ge 3) { $f[-1].Trim() } else { 'on' }"`) do set "P_BGM=%%b"
    echo tag=%%T  BGM=[!P_BGM!]
)
exit /b 0
