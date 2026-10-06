@echo off
REM ===================================================================
REM  ESP-Spot Christmas sounds: WAV -> Opus-in-OGG
REM  Encoding recipe is identical to the repo's own scripts/mp3_to_ogg.sh:
REM    16 kbps, mono, 16 kHz input rate, 60 ms frames
REM  Keeping the exact same recipe/format as the shipped assets matters:
REM  the firmware recreates its Opus decoder from the in-file sample rate
REM  (audio_service.cc SetDecodeSampleRate), so a non-standard rate would
REM  add a resampler path on the wake-word flow. Stock files declare 16 kHz.
REM  Requires ffmpeg (with libopus) on PATH.
REM  ASCII only -- keep this file plain ASCII + CRLF line endings.
REM ===================================================================
setlocal
cd /d "%~dp0"

where ffmpeg >nul 2>nul
if errorlevel 1 (
    echo [ERROR] ffmpeg not found on PATH.
    exit /b 1
)

if not exist "ogg" mkdir "ogg"

for %%F in (popup success) do (
    if not exist "wav\%%F.wav" (
        echo [ERROR] missing wav\%%F.wav - run: python make_christmas_sounds.py
        exit /b 1
    )
    echo Converting %%F.wav ...
    ffmpeg -y -v error -i "wav\%%F.wav" -c:a libopus -b:a 16k -ac 1 -ar 16000 -frame_duration 60 "ogg\%%F.ogg"
    if errorlevel 1 (
        echo [ERROR] ffmpeg failed on %%F
        exit /b 1
    )
    for %%S in ("ogg\%%F.ogg") do echo   -^> ogg\%%F.ogg  %%~zS bytes
)

echo.
echo Done. Chime pack is in ogg\

REM -------------------------------------------------------------------
REM  Optional spoken pack (Windows SAPI TTS):
REM    wav\<name>_santa.wav -> optional-voice\<name>.ogg
REM  Leading/trailing silence from SAPI is trimmed, otherwise the
REM  prompts carry 2-4 s of dead air.
REM -------------------------------------------------------------------
if not exist "optional-voice" mkdir "optional-voice"
set TRIM=silenceremove=start_periods=1:start_duration=0.02:start_threshold=-45dB,areverse,silenceremove=start_periods=1:start_duration=0.02:start_threshold=-45dB,areverse

for %%F in (popup success wificonfig) do (
    if exist "wav\%%F_santa.wav" (
        echo Converting %%F_santa.wav ...
        ffmpeg -y -v error -i "wav\%%F_santa.wav" -af "%TRIM%" -c:a libopus -b:a 24k -ac 1 -ar 16000 -frame_duration 60 "optional-voice\%%F.ogg"
        if errorlevel 1 (
            echo [ERROR] ffmpeg failed on %%F_santa
            exit /b 1
        )
        for %%S in ("optional-voice\%%F.ogg") do echo   -^> optional-voice\%%F.ogg  %%~zS bytes
    )
)

echo.
echo Done. Spoken pack (if built) is in optional-voice\
endlocal
exit /b 0
