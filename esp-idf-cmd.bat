@echo off
rem ============================================================
rem  ESP-Spot 开发环境启动器 (ESP-IDF v6.1)
rem  双击本文件即可打开一个配置好所有环境的 CMD 窗口
rem ============================================================
set MSYSTEM=
set IDF_SKIP_TOOLS_CHECK=1
set PATH=C:\Espressif\tools\idf-python\3.11.2;C:\Espressif\tools\idf-git\2.44.0\cmd;%PATH%
call C:\Espressif\frameworks\esp-idf-v6.1\export.bat
if errorlevel 1 (
    echo.
    echo [错误] ESP-IDF 环境激活失败，请截图本窗口内容。
    pause
    exit /b 1
)
echo.
echo ============================================================
echo  ESP-IDF v6.1 环境已就绪
echo  常用命令（先 cd 到例程目录）:
echo    idf.py set-target esp32s3    首次编译前设置芯片
echo    idf.py build                 编译
set "AITOY_PORT="
for /f "usebackq tokens=*" %%p in (`powershell -NoProfile -ExecutionPolicy Bypass -File "C:\AITOY\tools\find-com-port.ps1" 2^>nul`) do set "AITOY_PORT=%%p"
if not defined AITOY_PORT set "AITOY_PORT=COMx"
echo    idf.py -p %AITOY_PORT% flash      烧录（端口自动识别：tools\find-com-port.ps1）
echo    idf.py -p %AITOY_PORT% monitor    查看串口日志（退出按 Ctrl+]）
echo ============================================================
echo.
cmd /k
