@echo off
REM temp build helper (do not keep): build the readout tool simple_touch
set MSYSTEM=
set IDF_SKIP_TOOLS_CHECK=1
set IDF_SKIP_CHECK_SUBMODULES=1
set IDF_PATH=C:\AITOY\esp-idf-5.5
set PATH=C:\Espressif\tools\idf-python\3.11.2;C:\Espressif\tools\idf-git\2.44.0\cmd;%PATH%
call C:\AITOY\esp-idf-5.5\export.bat
if errorlevel 1 ( echo [ERROR] IDF env failed & exit /b 1 )
cd /d C:\AITOY\esp-spot\example\simple_touch
echo === building simple_touch (readout tool) ===
idf.py build
echo === BUILD EXIT CODE %errorlevel% ===
