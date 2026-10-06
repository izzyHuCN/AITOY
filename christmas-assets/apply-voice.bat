@echo off
REM ===================================================================
REM  ESP-Spot xiaozhi: switch the local prompt sounds (voice pack)
REM
REM    apply-voice.bat chime    festive chimes (default)
REM                               popup.ogg / success.ogg from ogg\
REM                               wificonfig.ogg restored to stock
REM    apply-voice.bat stock    restore the factory originals
REM                               all three from original\
REM
REM    (the old "santa" spoken-prompt mode was retired 2026-09-26: it used a
REM     Windows-SAPI voice from a different voice system, archived under
REM     C:\AITOY\_archive\旧SAPI语音链路\)
REM
REM  After switching: rebuild + flash, e.g.
REM     ..\build-idf55.bat ..\esp-spot\example\xiaozhi_wakeword_up
REM  (asset bytes are embedded at build time, so a rebuild is required)
REM
REM  ASCII only -- keep this file plain ASCII + CRLF line endings.
REM ===================================================================
setlocal

if "%~1"=="" goto :usage
set MODE=%~1

cd /d "%~dp0"
set ASSETS=..\esp-spot\example\xiaozhi_wakeword_up\main\assets
set COMMON=%ASSETS%\common
set ZHCN=%ASSETS%\locales\zh-CN

if not exist "%ASSETS%" (
    echo [ERROR] assets dir not found: %ASSETS%
    exit /b 1
)

if /i "%MODE%"=="chime" goto :chime
if /i "%MODE%"=="santa" goto :santa
if /i "%MODE%"=="stock" goto :stock
goto :usage

:chime
call :need "ogg\popup.ogg"
call :need "ogg\success.ogg"
call :need "original\wificonfig.ogg"
copy /y "ogg\popup.ogg"      "%COMMON%\popup.ogg"      >nul
copy /y "ogg\success.ogg"    "%COMMON%\success.ogg"    >nul
copy /y "original\wificonfig.ogg" "%ZHCN%\wificonfig.ogg" >nul
echo [OK] voice pack = chime  ^(festive wake chime + boot jingle^)
goto :done

:santa
REM 2026-09-26 已下线：这是 2026-09-21 用 Windows SAPI 合成的旧中文人声，与现在的
REM edge-tts 音色体系不是一套（会被听成"之前的音色"），源文件已归档到
REM _archive\旧SAPI语音链路\。要装人声请改用角色语音包那套流程（doll-voice\README.md）。
echo [ERROR] the "santa" prompt-voice mode is retired ^(old SAPI voice, archived^).
echo         use the doll voice packs instead: C:\AITOY\doll-voice\README.md
echo         allowed modes: chime ^| stock
exit /b 2

:stock
call :need "original\popup.ogg"
call :need "original\success.ogg"
call :need "original\wificonfig.ogg"
copy /y "original\popup.ogg"      "%COMMON%\popup.ogg"      >nul
copy /y "original\success.ogg"    "%COMMON%\success.ogg"    >nul
copy /y "original\wificonfig.ogg" "%ZHCN%\wificonfig.ogg" >nul
echo [OK] voice pack = stock  ^(factory originals^)
goto :done

:need
if not exist "%~1" (
    echo [ERROR] missing %~1 - see README in this folder
    exit /b 1
)
exit /b 0

:done
echo.
echo Now rebuild + flash so the new sounds are embedded:
echo    ..\build-idf55.bat ..\esp-spot\example\xiaozhi_wakeword_up
endlocal
exit /b 0

:usage
echo Usage: apply-voice.bat ^<chime^|stock^>
echo    chime  festive chimes (default)
echo    stock  restore factory originals
echo    (santa was retired 2026-09-26 -- old SAPI voice, see _archive)
endlocal
exit /b 2
