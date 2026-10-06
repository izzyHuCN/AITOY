@echo off
REM temp driver (do not keep): build the three touch sensitivity levels, one after another
cd /d C:\AITOY
echo ============ LEVEL 2 ============
call C:\AITOY\build-test-sens.bat 2
echo LEVEL2_EXIT=%errorlevel%
echo ============ LEVEL 3 ============
call C:\AITOY\build-test-sens.bat 3
echo LEVEL3_EXIT=%errorlevel%
echo ============ LEVEL 4 ============
call C:\AITOY\build-test-sens.bat 4
echo LEVEL4_EXIT=%errorlevel%
echo ============ ALL DONE ============
