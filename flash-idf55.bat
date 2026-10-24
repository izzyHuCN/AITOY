@echo off
setlocal
rem Build (incremental) + flash a project with the side-by-side ESP-IDF 5.5.
rem Unlike build-idf55.bat this does NOT run "idf.py set-target", so the
rem existing sdkconfig is kept, and unlike a monitor it does not open a blocking
rem blocking monitor - use it when you want to flash and then watch the log
rem yourself.
rem Usage: flash-idf55.bat <project-dir> [COM port] [full]
rem Default is app-only for initialized AITOY boards. full is explicit initialization.
set MSYSTEM=
set IDF_SKIP_TOOLS_CHECK=1
set IDF_SKIP_CHECK_SUBMODULES=1
set IDF_PATH=C:\AITOY\esp-idf-5.5
set PATH=C:\Espressif\tools\idf-python\3.11.2;C:\Espressif\tools\idf-git\2.44.0\cmd;%PATH%
call C:\AITOY\esp-idf-5.5\export.bat
if errorlevel 1 (
    echo [ERROR] ESP-IDF 5.5 environment activation failed
    exit /b 1
)
set "PROJ=%~1"
set "PORT=%~2"
REM Port: %2 wins if given; otherwise auto-detect (tools\find-com-port.ps1).
REM   Its stdout is the port name and nothing else; on failure it prints nothing
REM   to stdout and a hint to stderr -> an empty PORT means "no guess".
if "%PORT%"=="" (
    for /f "usebackq tokens=*" %%p in (`powershell -NoProfile -ExecutionPolicy Bypass -File "C:\AITOY\tools\find-com-port.ps1"`) do set "PORT=%%p"
)
if "%PORT%"=="" (
    echo [ERROR] no serial port found - refusing to guess.
    echo         Plug the board in and retry, or pass it: flash-idf55.bat ^<project-dir^> COMx
    exit /b 3
)

rem A leftover "idf.py monitor" from an earlier session keeps the port open and
rem makes the flash fail with a port error. Clear such processes first.
powershell -NoProfile -Command "Get-CimInstance Win32_Process | Where-Object { $_.Name -eq 'python.exe' -and $_.CommandLine -match 'idf_monitor' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force }" >nul 2>nul
ping -n 3 127.0.0.1 >nul

cd /d "%PROJ%"
echo === IDF 5.5 build + flash in %CD%  (port %PORT%) ===
"C:\Espressif\python_env\idf5.5_py3.11_env\Scripts\python.exe" "%IDF_PATH%\tools\idf.py" build
if errorlevel 1 exit /b 1
REM Full initialization is an explicit mode, never the menu/default.
if /i "%~3"=="full" goto :full_flash
set "APPNAME="
for /f "usebackq tokens=*" %%n in (`powershell -NoProfile -Command "(Get-Content -Raw -LiteralPath 'build\project_description.json' ^| ConvertFrom-Json).project_name"`) do set "APPNAME=%%n"
if not defined APPNAME (
    echo [ERROR] Cannot determine built application name.
    exit /b 2
)
powershell -NoProfile -ExecutionPolicy Bypass -File "C:\AITOY\tools\flash-app-safe.ps1" -Port "%PORT%" -App "build\%APPNAME%.bin"
if errorlevel 1 exit /b 1
echo [OK] active application replaced; partition/resources/NVS preserved.
exit /b 0
:full_flash
echo [NOTICE] Explicit FULL initialization: bootloader/partition/default assets may be replaced.
"C:\Espressif\python_env\idf5.5_py3.11_env\Scripts\python.exe" "%IDF_PATH%\tools\idf.py" -p "%PORT%" flash
rem 关键：把真实退出码传出去。末尾的 echo 会把 errorlevel 冲成 0，调用方就会把失败当成功。
if errorlevel 1 (
    echo [ERROR] flash failed - 看上面 idf.py 的报错（板子深睡就敲板子/按 KEY/拔插电池）
    exit /b 1
)
echo [OK] flash done (%PORT%)
exit /b 0
