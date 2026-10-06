@echo off
REM temp diagnostic: run the CMake configure (reconfigure) for a given build dir
REM usage: diag-reconfigure-dir.bat <buildDirAbsPath>
setlocal
set BUILD=%~1
set MSYSTEM=
set IDF_SKIP_TOOLS_CHECK=1
set IDF_SKIP_CHECK_SUBMODULES=1
set IDF_PATH=C:\AITOY\esp-idf-5.5
set PATH=C:\Espressif\tools\idf-python\3.11.2;C:\Espressif\tools\idf-git\2.44.0\cmd;%PATH%
call C:\AITOY\esp-idf-5.5\export.bat
cd /d C:\AITOY\esp-spot\example\xiaozhi_wakeword_up
echo === idf.py -B %BUILD% reconfigure ===
idf.py -DSDKCONFIG="C:\AITOY\esp-spot\example\xiaozhi_wakeword_up\sdkconfig.console-bear_teddy" -B "%BUILD%" reconfigure
echo === IDFPY_EXIT=%ERRORLEVEL% ===
