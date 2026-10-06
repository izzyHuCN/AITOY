@echo off
setlocal enabledelayedexpansion
set MSYSTEM=
set IDF_SKIP_TOOLS_CHECK=1
set IDF_PATH=C:\AITOYsp-idf-5.5
set PATH=C:spressif	ools\idf-python.11.2;C:spressif	ools\idf-git.44.0\cmd;%PATH%
call C:\AITOYsp-idf-5.5xport.bat >nul 2>nul
echo AFTER_EXPORT_ERRORLEVEL=%errorlevel%
if errorlevel 1 ( echo [ERROR] IDF 5.5 env failed \& exit /b 1 )
echo REACHED_AFTER_IF
