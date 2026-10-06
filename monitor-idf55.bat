@echo off
rem Open a serial monitor for a project with the side-by-side ESP-IDF 5.5.
rem Usage: monitor-idf55.bat <project-dir> [COM port]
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
set PROJ=%1
set PORT=%2
REM Port: %2 wins if given; otherwise auto-detect (tools\find-com-port.ps1).
REM   Its stdout is the port name and nothing else; on failure it prints nothing
REM   to stdout and a hint to stderr -> an empty PORT means "no guess".
if "%PORT%"=="" (
    for /f "usebackq tokens=*" %%p in (`powershell -NoProfile -ExecutionPolicy Bypass -File "C:\AITOY\tools\find-com-port.ps1"`) do set "PORT=%%p"
)
if "%PORT%"=="" (
    echo [ERROR] no serial port found - refusing to open a monitor.
    echo         Plug the board in and retry, or pass it: monitor-idf55.bat ^<project-dir^> COMx
    exit /b 3
)
cd /d %PROJ%
echo === monitor on %PORT% (quit with Ctrl+]) ===
idf.py -p %PORT% monitor
echo === monitor closed ===
