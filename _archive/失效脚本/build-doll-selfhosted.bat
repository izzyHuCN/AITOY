@echo off
rem 预编译「自建线路」固件（火山+豆包+DeepSeek），不烧录。
rem 产物在 build-selfhosted\，与线路 A 的 build\ 互不干扰；
rem 两个目录都预热后，切换线路只需重新烧录（约半分钟）。
set MSYSTEM=
set IDF_SKIP_TOOLS_CHECK=1
set IDF_SKIP_CHECK_SUBMODULES=1
set IDF_PATH=C:\AITOY\esp-idf-5.5
set PATH=C:\Espressif\tools\idf-python\3.11.2;C:\Espressif\tools\idf-git\2.44.0\cmd;%PATH%
call C:\AITOY\esp-idf-5.5\export.bat
if errorlevel 1 (
    echo [ERROR] ESP-IDF 5.5 环境激活失败
    exit /b 1
)
set XZ=C:\AITOY\esp-spot\example\xiaozhi_wakeword_up
set SDKCONFIG_DEFAULTS=%XZ%\sdkconfig.defaults;%XZ%\sdkconfig.defaults.esp32s3;%XZ%\sdkconfig.defaults.selfhosted
cd /d %XZ%
echo === 构建自建线路固件（-DSDKCONFIG=sdkconfig.selfhosted -> build-selfhosted）===
rem 注意：SDKCONFIG 必须以 CMake 变量形式传入（-DSDKCONFIG=...）。
rem 只设同名环境变量不起作用：IDF 仍会读主 sdkconfig，而"已有值优先于 defaults"，
rem 结果就是编出来的固件仍然指向官方地址。
idf.py -DSDKCONFIG="%XZ%\sdkconfig.selfhosted" -B "%XZ%\build-selfhosted" build
set RC=%errorlevel%
if /i "%~1"=="flash" (
    echo === 烧录到 COM5 ===
    idf.py -DSDKCONFIG="%XZ%\sdkconfig.selfhosted" -B "%XZ%\build-selfhosted" -p COM5 flash
    set RC=%errorlevel%
)
echo === exit code %RC% ===
