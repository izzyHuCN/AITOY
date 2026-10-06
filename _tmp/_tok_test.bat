@echo off
setlocal enabledelayedexpansion
set "F=C:\AITOY\tools\touch-profiles.txt"
set "TAG=cookie_r25"
echo --- tokens=1-10 ---
for /f "usebackq tokens=1-10 delims=|" %%a in (`findstr /v /b /c:"#" "%F%"`) do (
    if /i "%%a"=="%TAG%" (
        echo a=[%%a]
        echo h=[%%h]
        echo i=[%%i]
        echo j=[%%j]
    )
)
echo --- tokens=1-10 with 9-col row (santa) ---
set "TAG=santa"
for /f "usebackq tokens=1-10 delims=|" %%a in (`findstr /v /b /c:"#" "%F%"`) do (
    if /i "%%a"=="%TAG%" (
        echo h=[%%h] i=[%%i] j=[%%j]
    )
)
echo --- raw findstr line for cookie_r25, piped through a helper that shows fields ---
echo --- tokens=1,2,3,4,5,6,7,8,9,10 explicit ---
set "TAG=cookie_r25"
for /f "usebackq tokens=1,2,3,4,5,6,7,8,9,10 delims=|" %%a in (`findstr /v /b /c:"#" "%F%"`) do (
    if /i "%%a"=="%TAG%" echo j=[%%j]
)
exit /b 0
