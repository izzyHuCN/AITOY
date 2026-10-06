@echo off
REM  menusnippet test: same take as ESP-Spot menu :profile_row/:pincnt
REM  (tokens=1-8 + re-split of %%h by the pipe char), prints what the menu would get.
setlocal enabledelayedexpansion
set "F=C:\AITOY\tools\touch-profiles.txt"
for %%T in (santa bear_teddy cookie_r25 elf cookie_r25_bgm) do (
    set "PVTAG="
    set "PVIO3=" & set "PVIO9=" & set "PVIO13=" & set "PVIO14=" & set "PVIO14X="
    for /f "usebackq tokens=1-8 delims=|" %%a in (`findstr /v /b /c:"#" "%F%"`) do (
        if not "%%a"=="product_tag" (
            if /i "%%a"=="%%T" (
                set "PVTAG=%%a"
                set "PVIO3=%%e"
                set "PVIO9=%%f"
                set "PVIO13=%%g"
                set "PVIO14X=%%h"
            )
        )
    )
    set "PVIO14="
    for /f "tokens=1 delims=|" %%z in ("!PVIO14X!") do set "PVIO14=%%z"
    call :pincnt "!PVIO3!" PC3
    call :pincnt "!PVIO9!" PC9
    call :pincnt "!PVIO13!" PC13
    call :pincnt "!PVIO14!" PC14
    echo %%T -^> tag=[!PVTAG!] IO3=!PVIO3!^(!PC3!^) IO9=!PVIO9!^(!PC9!^) IO13=!PVIO13!^(!PC13!^) IO14=!PVIO14!^(!PC14!^)
)
exit /b 0

:pincnt
set "PC=0"
if /i "%~1"=="hand"  set "PC=2"
if /i "%~1"=="foot"  set "PC=2"
if /i "%~1"=="belly" set "PC=4"
if /i "%~1"=="head"  set "PC=2"
if /i "%~1"=="nose"  set "PC=2"
if /i "%~1"=="hat"   set "PC=1"
if /i "%~1"=="neck"  set "PC=1"
set "%~2=%PC%"
exit /b 0
