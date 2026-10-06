@echo off
setlocal enabledelayedexpansion
set MSYSTEM=
set IDF_SKIP_TOOLS_CHECK=1
set IDF_SKIP_CHECK_SUBMODULES=1
set IDF_PATH=C:\AITOYsp-idf-5.5
set PATH=C:spressif	ools\idf-python.11.2;C:spressif	ools\idf-git.44.0\cmd;%PATH%
call C:\AITOYsp-idf-5.5xport.bat >nul
echo RUN1_ERRORLEVEL=%errorlevel%
call C:\AITOYsp-idf-5.5xport.bat >nul
echo RUN2_ERRORLEVEL=%errorlevel%
call C:\AITOYsp-idf-5.5xport.bat >nul
echo RUN3_ERRORLEVEL=%errorlevel%
