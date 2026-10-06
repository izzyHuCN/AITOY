@echo off
rem  Temp: replicate ESP-Spot menu :check_role lookup (findstr + for /f tokens=1,2,3)
rem  to prove the "final version" marker in list-roles.ps1 -Numbered output
rem  does not break the menu. Reads only C:\AITOY\_tmp\aitoy-roles.txt.
setlocal enabledelayedexpansion
set "LIST=C:\AITOY\_tmp\aitoy-roles.txt"
for %%I in (a-1-1 santa a-1-2 santa_r05 a-1-3 a-1-4 a-2-1 child b-3-2) do (
    set "ROLE_IN=%%I"
    set "ROLE_KEY="
    set "ROLE_ZH="
    for /f "tokens=1,2,3" %%A in ('findstr /r /i /c:"^ *!ROLE_IN! " "%LIST%"') do (
        set "ROLE_KEY=%%B"
        set "ROLE_ZH=%%C"
    )
    if "!ROLE_KEY!"=="" (echo   IN=%%I  -^>  NOT_FOUND ) else (echo   IN=%%I  -^>  KEY=!ROLE_KEY!  ZH=!ROLE_ZH!)
)
set "EXLINE="
for /f "tokens=1,2,3" %%A in ('findstr /r /c:"^ *[ab]-[0-9]" "%LIST%"') do (
    if not defined EXLINE set "EXLINE=%%A = %%B (%%C)"
)
echo   show_example: !EXLINE!
endlocal
