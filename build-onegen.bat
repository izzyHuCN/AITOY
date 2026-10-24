@echo off
rem Build the two "one generation" (local only, no cloud) flavours:
rem   A = 4 touch pads + BGM (tap to play) + shake + ring
rem   B = no touch at all; every shake plays one random clip from the pack
rem Both are persona independent: the doll's voice comes from the asset pack,
rem which downgrade-onegen.ps1 flashes together with the app.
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

echo === one generation A (touch + bgm + shake) ===
idf.py -DSDKCONFIG=sdkconfig.onegen-a -B build-onegen-a build
if errorlevel 1 (
    echo [ERROR] A build failed
    exit /b 1
)

echo === one generation B (shake only, random clip) ===
idf.py -DSDKCONFIG=sdkconfig.onegen-b -B build-onegen-b build
if errorlevel 1 (
    echo [ERROR] B build failed
    exit /b 1
)

echo === done ===
dir /b build-onegen-a\xiaozhi.bin build-onegen-b\xiaozhi.bin
