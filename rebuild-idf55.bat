@echo off
rem Incremental rebuild with the side-by-side ESP-IDF 5.5 installation.
rem Like build-idf55.bat, but does NOT run "idf.py set-target", so the
rem existing sdkconfig is kept (set-target deletes sdkconfig and rebuilds it
rem from sdkconfig.defaults, which discards any manual menuconfig tweaks and
rem forces a full rebuild).
rem Usage: rebuild-idf55.bat <project-dir> [extra idf.py args]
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
cd /d %1
shift
echo === IDF 5.5 incremental build in %CD% ===
idf.py build
echo === exit code %errorlevel% ===
