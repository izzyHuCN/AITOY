@echo off
REM ===================================================================
REM  Rebuild the resource packs (assets partition images) for every role.
REM
REM     build-all-packs.bat                 (no args) original 7 roles x zh/en/es
REM     build-all-packs.bat bear duck       only these roles
REM
REM  Each pack embeds: the 16 ogg clips + the MultiNet model + the wake
REM  word / display name from voices.json. Flash one with:
REM     C:\AITOY\flash-assets.bat <role> <lang> [COM]
REM
REM  Legacy wrapper: a failure only echoes one line and the exit code is
REM  always 0. Prefer build-all-packs.ps1 (all 45 roles x 3 langs = 135 packs).
REM  Run this after any change to voices.json / lines.json / the ogg clips.
REM  If a pack build fails, check build-pack.ps1 output (it needs the IDF
REM  python under C:\Espressif\python_env\idf5.5_py3.11_env).
REM ===================================================================
setlocal
set HERE=%~dp0
set ROLES=%*
if "%ROLES%"=="" set ROLES=santa child bear reindeer duck pumpkin_pillow pumpkin_monster

for %%R in (%ROLES%) do (
    for %%L in (zh en es) do (
        echo === %%R / %%L ===
        powershell -NoProfile -ExecutionPolicy Bypass -File "%HERE%build-pack.ps1" -Role %%R -Lang %%L
        if errorlevel 1 echo FAILED: %%R / %%L
    )
)

echo.
echo all requested packs are built
exit /b 0
