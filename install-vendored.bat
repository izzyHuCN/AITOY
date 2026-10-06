@echo off
rem Install two vendored pieces:
rem  1. micro-ecc sources into ESP-IDF 5.5 (its submodule commit is gone upstream)
rem  2. the ESP-Spot audio_board + tone_stream into ESP-ADF (the repo ships them
rem     to replace the ADF originals)
setlocal

echo === 1. micro-ecc into IDF 5.5 ===
set SRC=C:\AITOY\micro-ecc-tmp
set DST=C:\AITOY\esp-idf-5.5\components\bootloader\subproject\components\micro-ecc\micro-ecc
if not exist "%SRC%\uECC.c" (
    echo [ERROR] micro-ecc sources not found in %SRC%
    exit /b 1
)
if not exist "%DST%" mkdir "%DST%"
xcopy "%SRC%\*" "%DST%\" /E /Y /Q >nul
if exist "%DST%\uECC.c" (echo    micro-ecc OK) else (echo    [ERROR] copy failed & exit /b 1)

echo === 2. ESP-Spot board components into ESP-ADF ===
set SPOT=C:\AITOY\esp-spot\example\adf\components
set ADF=C:\AITOY\esp-adf\components

if not exist "%ADF%\audio_board.adf-orig" (
    move "%ADF%\audio_board" "%ADF%\audio_board.adf-orig" >nul
    echo    original audio_board backed up
) else (
    echo    original audio_board already backed up
)
xcopy "%SPOT%\audio_board\*" "%ADF%\audio_board\" /E /Y /Q >nul
if exist "%ADF%\audio_board\esp32_s3_spot" (echo    audio_board replaced) else (echo    [WARN] esp32_s3_spot missing)

if not exist "%ADF%\audio_stream\tone_stream.c.adf-orig" (
    move "%ADF%\audio_stream\tone_stream.c" "%ADF%\audio_stream\tone_stream.c.adf-orig" >nul
    echo    original tone_stream.c backed up
)
copy /Y "%SPOT%\tone_stream.c" "%ADF%\audio_stream\tone_stream.c" >nul
echo    tone_stream.c replaced

echo === done ===
