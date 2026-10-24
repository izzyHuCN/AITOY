@echo off
rem Build the "local-only" (no Wi-Fi, no cloud) variant used for panels whose
rem microphone or codec did not survive assembly. Separate build dir so the
rem normal profile builds are untouched.
set MSYSTEM=
set IDF_SKIP_TOOLS_CHECK=1
set IDF_SKIP_CHECK_SUBMODULES=1
set IDF_PATH=C:\AITOY\esp-idf-5.5
set PATH=C:\Espressif\tools\idf-python\3.11.2;C:\Espressif\tools\idf-git\2.44.0\cmd;%PATH%
call C:\AITOY\esp-idf-5.5\export.bat
if errorlevel 1 (
    echo [ERROR] ESP-IDF 5.5 env failed
    exit /b 1
)
cd /d C:\AITOY\esp-spot\example\xiaozhi_wakeword_up
idf.py -DSDKCONFIG=sdkconfig.localonly -B build-localonly build
echo === exit code %errorlevel% ===
