@echo off
REM ===================================================================
REM  Rebuild doll touch voice packs (legacy wrapper; current engine = volc,
REM  edge is only the fallback). No args rebuilds the original 7 roles; for
REM  all 45 roles x zh/en/es use regen-all-volc.ps1.
REM
REM     make-all-packs.bat                  rebuild the original 7 roles x zh/en/es
REM     make-all-packs.bat bear duck        rebuild only these roles
REM
REM  Clips land in <role>\<lang>\ogg\ (raw ogg, NOT the .bin pack). Add -Install to a single
REM  make-pack-tts.ps1 call when you want them in the firmware.
REM ===================================================================
setlocal
set HERE=%~dp0
set ROLES=%*
if "%ROLES%"=="" set ROLES=santa child bear reindeer duck pumpkin_pillow pumpkin_monster

for %%R in (%ROLES%) do (
    for %%L in (zh en es) do (
        echo === %%R / %%L ===
        powershell -NoProfile -ExecutionPolicy Bypass -File "%HERE%make-pack-tts.ps1" -Role %%R -Lang %%L
        if errorlevel 1 echo FAILED: %%R / %%L
    )
)

echo.
echo all requested packs are done
exit /b 0
