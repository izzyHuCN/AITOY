@echo off
REM temp diagnostic: two CONCURRENT idf.py reconfigure runs on the SAME scratch build dir
REM   (_tmp\build-diag) to test whether overlapping component-manager runs in one build dir
REM   reproduce "Invalid field name / Manifest is not valid".
setlocal
set MSYSTEM=
set IDF_SKIP_TOOLS_CHECK=1
set IDF_SKIP_CHECK_SUBMODULES=1
set IDF_PATH=C:\AITOY\esp-idf-5.5
set PATH=C:\Espressif\tools\idf-python\3.11.2;C:\Espressif\tools\idf-git\2.44.0\cmd;%PATH%
call C:\AITOY\esp-idf-5.5\export.bat >nul 2>&1
cd /d C:\AITOY\esp-spot\example\xiaozhi_wakeword_up
echo === launching two concurrent reconfigure runs on _tmp\build-diag ===
start "raceA" /b cmd /c "idf.py -DSDKCONFIG=C:\AITOY\esp-spot\example\xiaozhi_wakeword_up\sdkconfig.console-bear_teddy -B C:\AITOY\_tmp\build-diag reconfigure > C:\AITOY\_tmp\race-A.log 2>&1"
start "raceB" /b cmd /c "idf.py -DSDKCONFIG=C:\AITOY\esp-spot\example\xiaozhi_wakeword_up\sdkconfig.console-bear_teddy -B C:\AITOY\_tmp\build-diag reconfigure > C:\AITOY\_tmp\race-B.log 2>&1"
echo === waiting for both ===
:wait
timeout /t 5 /nobreak >nul
tasklist /fi "imagename eq python.exe" | find /i "python.exe" >nul && goto :wait
echo === done, see race-A.log / race-B.log ===
