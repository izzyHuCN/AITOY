@echo off
REM ===================================================================
REM  Regenerate the three "方案一" delivery packages (zh/en/es) + zips.
REM
REM     make-delivery-all.bat
REM
REM  Each package = 45 roles x 19 audio per language (16 clips + 3 BGM),
REM  + 音频清单.csv + README.md, written to C:\AITOY\交付素材_方案一_<语言>音频\.
REM
REM  Run this LAST: volc TTS is not byte-reproducible, so any later
REM  regeneration of the clips makes these packages stale.
REM ===================================================================
setlocal
cd /d "%~dp0"

echo ============================================================
echo   生成交付音频包（中文 / 英文 / 西语 + zip）
echo ============================================================
echo.

set FAILED=0
for %%L in (zh en es) do (
    echo === 打包 %%L ===
    powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0doll-voice\make-delivery-audio.ps1" -Lang %%L -Mp3 -Force
    if errorlevel 1 (
        echo   [ERROR] %%L 打包失败
        set FAILED=1
    )
    echo.
)

echo === 压缩成 zip ===
if "%FAILED%"=="1" (
    echo   [跳过] 有语言打包失败：不重做 zip，避免把上一版好包换成残缺包。修好后重跑本脚本。
    goto :done
)
powershell -NoProfile -Command "foreach ($d in @('交付素材_方案一_中文音频','交付素材_方案一_英文音频','交付素材_方案一_西语音频')) { $zip = Join-Path 'C:\AITOY' ($d + '.zip'); if (Test-Path $zip) { Remove-Item $zip -Force }; Compress-Archive -Path (Join-Path 'C:\AITOY' $d) -DestinationPath $zip -CompressionLevel Optimal; Write-Host ('   ' + $zip + '  ' + [math]::Round((Get-Item $zip).Length / 1MB, 2) + ' MB') }"

:done
echo.
echo 完成。交付件在 C:\AITOY\交付素材_方案一_*（目录 + zip）
pause
if "%FAILED%"=="1" exit /b 1
