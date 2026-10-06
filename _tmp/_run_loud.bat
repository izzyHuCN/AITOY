@echo off
REM Temp wrapper (lives in _tmp): build the "loud" level and capture everything.
REM Same pattern the earlier sessions used for _build-v1-clean.log / _build-custom.exit.
cd /d C:\AITOY
call C:\AITOY\build-test-sens.bat loud > C:\AITOY\_tmp\_build-loud.log 2>&1
echo %errorlevel% > C:\AITOY\_tmp\_build-loud.exit
