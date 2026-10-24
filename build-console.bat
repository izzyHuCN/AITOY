@echo off
REM ===================================================================
REM  Build / flash the SELF-HOSTED CONSOLE firmware variant.
REM
REM     build-console.bat cn          build the Chinese-wake-word console build
REM     build-console.bat cn flash [COMx]   ... and flash it (COMx omitted = auto-detect)
REM     build-console.bat en          build the English-wake-word console build
REM     build-console.bat en flash [COMx]   ... and flash it (COMx omitted = auto-detect)
REM
REM  Why: on the self-hosted line the device check-in (OTA) is served by the
REM  Java console on port 8002, not by the Python server (which has no OTA
REM  routes in console mode). So the doll needs a firmware whose OTA URL points
REM  at the console. Two builds, because esp-sr can only phonemise ONE wake-word
REM  language per firmware:
REM     cn  -> sdkconfig.console     build-console     (Chinese packs)
REM     en  -> sdkconfig.console-en  build-console-en  (English/Spanish packs)
REM ===================================================================
setlocal
set XZ=C:\AITOY\esp-spot\example\xiaozhi_wakeword_up

set LANG_ARG=%~1
if /i "%LANG_ARG%"=="en" (
    set SDKCONF=%XZ%\sdkconfig.console-en
    set BUILDDIR=%XZ%\build-console-en
    set VARIANT=英文唤醒 + 智控台线路
) else (
    set SDKCONF=%XZ%\sdkconfig.console
    set BUILDDIR=%XZ%\build-console
    set VARIANT=中文唤醒 + 智控台线路
)

set MSYSTEM=
set IDF_SKIP_TOOLS_CHECK=1
set IDF_SKIP_CHECK_SUBMODULES=1
set IDF_PATH=C:\AITOY\esp-idf-5.5
set PATH=C:\Espressif\tools\idf-python\3.11.2;C:\Espressif\tools\idf-git\2.44.0\cmd;%PATH%
call C:\AITOY\esp-idf-5.5\export.bat
if errorlevel 1 ( echo [ERROR] IDF 5.5 env failed & exit /b 1 )

powershell -NoProfile -Command "Get-CimInstance Win32_Process | Where-Object { $_.Name -eq 'python.exe' -and $_.CommandLine -match 'idf_monitor' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force }" >nul 2>nul
ping -n 3 127.0.0.1 >nul

cd /d %XZ%
echo === %VARIANT% : -DSDKCONFIG=%SDKCONF% -B %BUILDDIR% ===
"C:\Espressif\python_env\idf5.5_py3.11_env\Scripts\python.exe" "%IDF_PATH%\tools\idf.py" -DSDKCONFIG="%SDKCONF%" -B "%BUILDDIR%" build
if errorlevel 1 ( echo [ERROR] build failed & exit /b 1 )

if /i "%~2"=="flash" goto :do_flash
exit /b 0

REM ===================================================================
REM  Port: %3 wins if given; otherwise auto-detect.
REM  Single implementation: C:\AITOY\tools\find-com-port.ps1
REM    stdout = the port name and nothing else, so for /f captures it directly.
REM    On failure it writes a Chinese hint to stderr and prints no stdout at all,
REM    so an empty PORT means "no guess": say what to do and exit non-zero.
REM ===================================================================
:do_flash
set "PORT=%~3"
if not defined PORT (
    for /f "usebackq tokens=*" %%p in (`powershell -NoProfile -ExecutionPolicy Bypass -File "C:\AITOY\tools\find-com-port.ps1"`) do set "PORT=%%p"
)
if not defined PORT (
    echo.
    echo [ERROR] no serial port found - refusing to guess.
    echo         Plug the board in and retry, or pass it: build-console.bat cn flash COMx
    exit /b 3
)
echo === flashing to %PORT% ===
powershell -NoProfile -ExecutionPolicy Bypass -File "C:\AITOY\tools\flash-app-safe.ps1" -Port %PORT% -App "%BUILDDIR%\xiaozhi.bin"
if errorlevel 1 ( echo [ERROR] flash failed & exit /b 1 )
echo [OK] 已烧录：%VARIANT%（串口 %PORT%）
echo      开机日志应显示  OTA server in use: 与 sdkconfig.console 的 CONFIG_OTA_URL 一致
exit /b 0
