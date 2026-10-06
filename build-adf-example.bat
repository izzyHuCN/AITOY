@echo off
rem Build an ESP-ADF v2.x example. ESP-ADF v2.x needs ESP-IDF 5.x, so this uses
rem the side-by-side ESP-IDF 5.5 installation instead of the default 6.1.
set MSYSTEM=
set IDF_SKIP_TOOLS_CHECK=1
rem Some optional IDF submodules (Bluetooth controller libs, tests) are not
rem fetched; skip the build-time submodule check.
set IDF_SKIP_CHECK_SUBMODULES=1
set IDF_PATH=C:\AITOY\esp-idf-5.5
set ADF_PATH=C:\AITOY\esp-adf
set PATH=C:\Espressif\tools\idf-python\3.11.2;C:\Espressif\tools\idf-git\2.44.0\cmd;%PATH%
call C:\AITOY\esp-idf-5.5\export.bat
if errorlevel 1 (
    echo [ERROR] ESP-IDF 5.5 environment activation failed
    exit /b 1
)
cd /d %1
echo === target: esp32s3 ===
idf.py set-target esp32s3
echo === build ===
idf.py build
echo === exit code %errorlevel% ===
