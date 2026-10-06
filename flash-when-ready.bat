@echo off
setlocal enabledelayedexpansion
title 自动等待串口并烧录（深睡修复版）
set MSYSTEM=
set IDF_SKIP_TOOLS_CHECK=1
set IDF_PATH=C:\Espressif\frameworks\esp-idf-v6.1
set PATH=C:\Espressif\tools\idf-python\3.11.2;C:\Espressif\tools\idf-git\2.44.0\cmd;%PATH%
echo 正在激活 ESP-IDF 环境（约 10 秒）...
call %IDF_PATH%\export.bat >nul 2>&1
cd /d C:\AITOY\esp-spot\example\any_wake_deepsleep
echo.
echo ==========================================================
echo   环境已就绪 —— 现在请立刻做下面任意一件事唤醒板子：
echo ----------------------------------------------------------
echo     A. 按住板上【下方按钮】(KEY / IO12) 不放
echo     B. 若 A 无效，改按【上方按钮】(BOOT / IO0)
echo     C. 若都无效，把电池插头拔掉再插回（重新上电）
echo.
echo   本脚本每 2 秒检测一次串口，一发现就自动烧录
echo   （烧录开始后就可以松手了）
echo ==========================================================
echo.
set /a tries=0
:wait
set PORT=
for /f "usebackq tokens=*" %%p in (`powershell -NoProfile -ExecutionPolicy Bypass -File C:\AITOY\tools\find-com-port.ps1 2^>nul`) do set PORT=%%p
if not defined PORT (
    set /a tries+=1
    echo   第 !tries! 次检测：还没看到串口...
    ping -n 2 127.0.0.1 >nul
    goto :wait
)
echo.
echo   *** 检测到串口 !PORT! ，立即开始烧录 ***
echo.
idf.py -p !PORT! flash
if errorlevel 1 (
    echo.
    echo   烧录未成功（可能板子又睡回去了）。继续等待串口，请再次按键唤醒...
    goto :wait
)
echo.
echo   烧录成功！进入监视器。
echo   注意：10 秒不动板子会进入深度睡眠（串口会消失，这是正常的），
echo         敲一下板子就应该能唤醒它。
echo.
idf.py -p !PORT! monitor
pause
