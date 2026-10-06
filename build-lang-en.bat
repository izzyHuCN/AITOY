@echo off
REM ===================================================================
REM  Build (and optionally flash) the ENGLISH wake-word firmware variant.
REM
REM     build-lang-en.bat              build only
REM     build-lang-en.bat flash [COMx]  build + flash (COMx omitted = auto-detect)
REM
REM  Why this exists: esp-sr turns command words into phonemes at build
REM  time - CONFIG_SR_MN_CN_MULTINET7_QUANT uses the direct pinyin path,
REM  CONFIG_SR_MN_EN_MULTINET7_QUANT uses the English flite-g2p path.
REM  Only ONE of them can be active per firmware, so:
REM     sdkconfig      (build\)        -> Chinese wake words  (default)
REM     sdkconfig.en   (build-en\)     -> English wake words  (en/es dolls)
REM     sdkconfig.selfhosted (build-selfhosted\) -> Chinese, self-hosted line
REM ===================================================================
setlocal
set XZ=C:\AITOY\esp-spot\example\xiaozhi_wakeword_up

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
echo === building ENGLISH variant: -DSDKCONFIG=sdkconfig.en -B build-en ===
idf.py -DSDKCONFIG="%XZ%\sdkconfig.en" -B "%XZ%\build-en" build
if errorlevel 1 ( echo [ERROR] build failed & exit /b 1 )

if /i "%1"=="flash" goto :do_flash
exit /b 0

REM ===================================================================
REM  Port: %2 wins if given; otherwise auto-detect.
REM  Single implementation: C:\AITOY\tools\find-com-port.ps1
REM    stdout = the port name and nothing else, so for /f captures it directly.
REM    On failure it writes a Chinese hint to stderr and prints no stdout at all,
REM    so an empty PORT means "no guess": say what to do and exit non-zero.
REM ===================================================================
:do_flash
set "PORT=%~2"
if not defined PORT (
    for /f "usebackq tokens=*" %%p in (`powershell -NoProfile -ExecutionPolicy Bypass -File "C:\AITOY\tools\find-com-port.ps1"`) do set "PORT=%%p"
)
if not defined PORT (
    echo.
    echo [ERROR] no serial port found - refusing to guess.
    echo         Plug the board in and retry, or pass it: build-lang-en.bat flash COMx
    exit /b 3
)
echo === flashing build-en to %PORT% ===
idf.py -DSDKCONFIG="%XZ%\sdkconfig.en" -B "%XZ%\build-en" -p %PORT% flash
if errorlevel 1 ( echo [ERROR] flash failed & exit /b 1 )
echo [OK] English wake-word firmware is on the board (port %PORT%).
echo       Use it with EN/ES voice packs; Chinese packs need build\ (sdkconfig).
exit /b 0
