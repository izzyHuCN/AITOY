@echo off
call C:\AITOY\build-test-profile.bat %1 > C:\AITOY\_tmp\_profile-%1.log 2>&1
exit /b %errorlevel%
