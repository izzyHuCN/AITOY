@echo off
REM temp helper: flash the already-built bear_teddy firmware via esptool only (no CMake/manifest)
setlocal
set MSYSTEM=
set IDF_SKIP_TOOLS_CHECK=1
set IDF_SKIP_CHECK_SUBMODULES=1
set IDF_PATH=C:\AITOY\esp-idf-5.5
set PATH=C:\Espressif\tools\idf-python\3.11.2;C:\Espressif\tools\idf-git\2.44.0\cmd;%PATH%
call C:\AITOY\esp-idf-5.5\export.bat >nul 2>&1
cd /d C:\AITOY\esp-spot\example\xiaozhi_wakeword_up\build-bear_teddy
echo === esptool: %CD% ===
python -m esptool version
echo === write_flash @flash_args ===
python -m esptool --chip esp32s3 -p COM9 -b 460800 --before default_reset --after hard_reset write_flash @flash_args
echo === ESPTOOL_EXIT=%ERRORLEVEL% ===
