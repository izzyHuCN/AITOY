@echo off
REM temp diagnostic: reproduce the manifest failure in an isolated build dir UNDER _tmp
setlocal
set MSYSTEM=
set IDF_SKIP_TOOLS_CHECK=1
set IDF_SKIP_CHECK_SUBMODULES=1
set IDF_PATH=C:\AITOY\esp-idf-5.5
set PATH=C:\Espressif\tools\idf-python\3.11.2;C:\Espressif\tools\idf-git\2.44.0\cmd;%PATH%
call C:\AITOY\esp-idf-5.5\export.bat
cd /d C:\AITOY\esp-spot\example\xiaozhi_wakeword_up
echo === idf.py -B C:\AITOY\_tmp\build-diag reconfigure ===
idf.py -DSDKCONFIG="C:\AITOY\esp-spot\example\xiaozhi_wakeword_up\sdkconfig.console-bear_teddy" -B "C:\AITOY\_tmp\build-diag" reconfigure
echo === IDFPY_EXIT=%ERRORLEVEL% ===
