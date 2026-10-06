# -*- coding: utf-8 -*-
"""生成 build-test-sens.bat（GBK + CRLF）"""
import io
import os

BAT = r'''@echo off
REM ===================================================================
REM  玩偶触摸"灵敏度档位"测试固件（= build-test 的基础上只改触摸参数）
REM
REM      build-test-sens.bat 2              只编译 -> build-test-s2\xiaozhi.bin
REM      build-test-sens.bat 2 flash        编译 + 烧录（口自动识别）
REM      build-test-sens.bat 2 flash COMx   编译 + 烧录（显式指定串口）
REM
REM  三档（阈值 = (当前值-静止值)/静止值，达到阈值就算"摸到"；越低越灵）：
REM      2 -> 0.035  只降阈值，滤波/时序与 build-test 完全一样（单变量对照）
REM      3 -> 0.015  + 时序/滤波加灵敏：
REM                    charge 234->468、全扫周期 11->8ms、
REM                    smooth 400->600、baseline 100->40、scale 100->1000
REM      4 -> 0.008  与档3 同一套时序参数（接近"靠近就触发"）
REM
REM  为什么不直接复用 build-test.bat：那支写死了 build-test\ 与
REM  sdkconfig.console-test，而 build-test\ 里那份 bin 是 0.06 基线的对照物，
REM  用户已经烧过、要留着比。本脚本一行都不碰 build-test\，也不碰四份生产
REM  sdkconfig（生产四变体零影响：只读它们，不写）。
REM
REM  编完自检三条（缺一条就报错退出：不让人拿"看着像档3、其实是别的档"的
REM  bin 去烧板子 —— 第 5 个触点静默编译掉那次就是这么踩的）：
REM      1) build-test-sN\config\sdkconfig.h 里两个档位值对不对
REM      2) bin 里有 "touch sensitivity: threshold=0.0NN" 与 "sens level N"
REM      3) bin 里有 "TOUCH TEST MAPPING"（IO13=hand / IO14=foot）
REM
REM  读数/标定配套：测试菜单第 14 项（simple_touch 读数工具，5 通道实时值
REM  + 4 个候选阈值同时判定）。先读数、再决定烧哪一档，见
REM  C:\AITOY\触摸灵敏度调试.md
REM
REM  旧测试板保护闸（与 build-test.bat 同一套：只认板子 MAC，实现只走
REM  tools\find-board-mac.ps1 一处）。受保护 MAC = d0:cf:13:31:64:4c
REM  退出码：0 成功 / 1 编译或烧录失败 / 2 自检没过 / 3 没识别到串口
REM          / 4 认不出板子 MAC / 5 受保护（拒绝）/ 6 档位参数不对
REM ===================================================================
setlocal enabledelayedexpansion
set XZ=C:\AITOY\esp-spot\example\xiaozhi_wakeword_up
set LEVEL=%~1

if "%LEVEL%"=="2" (
    set MILLI=35
    set PAT=0.035
    set DIR=build-test-s2
    set SDKCONF=%XZ%\sdkconfig.console-test-s2
    set VARIANT=档2 阈值0.035（只降阈值，滤波/时序与 build-test 相同）
    goto :level_ok
)
if "%LEVEL%"=="3" (
    set MILLI=15
    set PAT=0.015
    set DIR=build-test-s3
    set SDKCONF=%XZ%\sdkconfig.console-test-s3
    set VARIANT=档3 阈值0.015 + charge468/8ms/smooth600/baseline40/scale1000
    goto :level_ok
)
if "%LEVEL%"=="4" (
    set MILLI=8
    set PAT=0.008
    set DIR=build-test-s4
    set SDKCONF=%XZ%\sdkconfig.console-test-s4
    set VARIANT=档4 阈值0.008 + 与档3 相同的时序参数
    goto :level_ok
)

echo.
echo [用法] build-test-sens.bat 2^|3^|4 [flash [COMx]]
echo        2 = 阈值0.035   3 = 阈值0.015   4 = 阈值0.008
echo        只编译不烧录：build-test-sens.bat 3
echo        编译并烧录  ：build-test-sens.bat 3 flash COM5
exit /b 6

:level_ok
set BUILDDIR=%XZ%\%DIR%

REM ---- 旧测试板保护闸：只在 flash 这条路查（纯编译不查，省一次 USB 探测）----
if /i not "%~2"=="flash" goto :gate_done
set "PROTECTED_MAC=d0:cf:13:31:64:4c"
set "GATE_MAC="
for /f "usebackq tokens=*" %%m in (`powershell -NoProfile -ExecutionPolicy Bypass -File "C:\AITOY\tools\find-board-mac.ps1"`) do set "GATE_MAC=%%m"
if not defined GATE_MAC (
    echo.
    echo [拒绝] 认不出这块板子的 MAC —— 按用户要求不烧【绝不猜是哪一块】。
    echo        上面那行提示说了原因与下一步（USB 插好 / 不是纯充电线 / 同时只插一块板）；
    echo        也可以先跑 测试菜单第 13 项 -> 1 端口体检 看一眼。
    exit /b 4
)
if /i not "!GATE_MAC!"=="!PROTECTED_MAC!" goto :gate_ok
if /i "%AITOY_ALLOW_PROTECTED: =%"=="1" (
    echo [提示] AITOY_ALLOW_PROTECTED=1：按你的要求动受保护的那块旧测试板 !PROTECTED_MAC!
    goto :gate_done
)
echo.
echo [拒绝] 当前插着的是你的**旧测试板**（!PROTECTED_MAC!）—— 按你的要求不烧、不改。
echo        这块是你插回来继续测的那台；烧测试固件会把它的固件覆盖掉。
echo        要测别的板子：拔掉它，插上要测的那块，重跑本项。
echo        确实要动它：先 set "AITOY_ALLOW_PROTECTED=1" 再跑本脚本（显式点名才放行）。
exit /b 5
:gate_ok
echo   保护闸：当前板子 MAC = !GATE_MAC!（不是受保护那块 !PROTECTED_MAC!）—— 可以继续
:gate_done

set MSYSTEM=
set IDF_SKIP_TOOLS_CHECK=1
set IDF_SKIP_CHECK_SUBMODULES=1
set IDF_PATH=C:\AITOY\esp-idf-5.5
set PATH=C:\Espressif\tools\idf-python\3.11.2;C:\Espressif\tools\idf-git\2.44.0\cmd;%PATH%
call C:\AITOY\esp-idf-5.5\export.bat
if errorlevel 1 ( echo [ERROR] IDF 5.5 env failed & exit /b 1 )

powershell -NoProfile -Command "Get-CimInstance Win32_Process | Where-Object { $_.Name -eq 'python.exe' -and $_.CommandLine -match 'idf_monitor' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force }" >nul 2>nul
ping -n 3 127.0.0.1 >nul

cd /d %XZ%
echo === %VARIANT% ===
echo === -DSDKCONFIG=%SDKCONF% -B %BUILDDIR% ===
idf.py -DSDKCONFIG="%SDKCONF%" -B "%BUILDDIR%" build
if errorlevel 1 ( echo [ERROR] build failed & exit /b 1 )

echo.
echo === 自检 1/3：配置里的档位值 ===
findstr /x /c:"#define CONFIG_ESP_SPOT_TOUCH_THRESHOLD_MILLI %MILLI%" "%BUILDDIR%\config\sdkconfig.h" >nul
if errorlevel 1 (
    echo [ERROR] 阈值没编进去：%BUILDDIR%\config\sdkconfig.h 里找不到
    echo         #define CONFIG_ESP_SPOT_TOUCH_THRESHOLD_MILLI %MILLI%
    echo         看 %SDKCONF% 里 CONFIG_ESP_SPOT_TOUCH_THRESHOLD_MILLI=%MILLI% 是否还在
    exit /b 2
)
findstr /x /c:"#define CONFIG_ESP_SPOT_TOUCH_SENS_LEVEL %LEVEL%" "%BUILDDIR%\config\sdkconfig.h" >nul
if errorlevel 1 (
    echo [ERROR] 档位标号没编进去：找不到 CONFIG_ESP_SPOT_TOUCH_SENS_LEVEL %LEVEL%
    exit /b 2
)
echo        OK: 阈值 milli=%MILLI%，档位 level=%LEVEL%

echo === 自检 2/3：bin 里的灵敏度启动串 ===
findstr /m /c:"touch sensitivity: threshold=%PAT%" "%BUILDDIR%\xiaozhi.bin" >nul
if errorlevel 1 (
    echo [ERROR] %BUILDDIR%\xiaozhi.bin 里没有 "touch sensitivity: threshold=%PAT%"
    echo         这份 bin 的阈值不是本档要的 %PAT%，别拿去烧
    exit /b 2
)
findstr /m /c:"sens level %LEVEL%" "%BUILDDIR%\xiaozhi.bin" >nul
if errorlevel 1 (
    echo [ERROR] %BUILDDIR%\xiaozhi.bin 里没有 "sens level %LEVEL%"
    exit /b 2
)
echo        OK: bin 里有 "touch sensitivity: threshold=%PAT%" 与 "sens level %LEVEL%"

echo === 自检 3/3：bin 里的测试映射 ===
findstr /m /c:"TOUCH TEST MAPPING" "%BUILDDIR%\xiaozhi.bin" >nul
if errorlevel 1 (
    echo [ERROR] %BUILDDIR%\xiaozhi.bin 里没有测试分支串 "TOUCH TEST MAPPING"
    echo         这份 bin 的 IO13/IO14 还是生产映射 belly/neck，别拿去验 hand/foot
    exit /b 2
)
echo        OK: bin 里有 "TOUCH TEST MAPPING" 分支

for %%A in ("%BUILDDIR%\xiaozhi.bin") do set BINSZ=%%~zA
set /a FREEB=4128768 - BINSZ
set /a FREEPCT=FREEB*100/4128768
echo [OK] 产物: %BUILDDIR%\xiaozhi.bin  大小 %BINSZ% 字节
echo      app 分区 0x3f0000 = 4128768 字节，余 %FREEB% 字节 （%FREEPCT%%%）

if /i "%~2"=="flash" goto :do_flash
echo.
echo 只编译（没烧）。烧录走批量烧录台：把计划表的「固件类型」写成
echo 测试灵敏度%LEVEL%（见 批量烧录计划.csv 的说明行），或本脚本加 flash。
exit /b 0

:do_flash
set "PORT=%~3"
if not defined PORT (
    for /f "usebackq tokens=*" %%p in (`powershell -NoProfile -ExecutionPolicy Bypass -File "C:\AITOY\tools\find-com-port.ps1"`) do set "PORT=%%p"
)
if not defined PORT (
    echo.
    echo [ERROR] 没识别到串口，不烧了【不猜端口】—— 请按上面的提示先让板子出现在系统里
    echo         也可以显式指定：build-test-sens.bat %LEVEL% flash COMx
    exit /b 3
)
echo === flashing %DIR% to !PORT! ===
idf.py -DSDKCONFIG="%SDKCONF%" -B "%BUILDDIR%" -p !PORT! flash
if errorlevel 1 ( echo [ERROR] flash failed & exit /b 1 )
echo [OK] 已烧录：%VARIANT%   串口 !PORT!
echo      开机日志应有：touch sensitivity: threshold=%PAT% ^(sens level %LEVEL%^)
echo      接着烧资源包 + 绑云端：菜单第 15 项，或 flash-assets.bat santa zh !PORT!
exit /b 0
'''

path = r'C:\AITOY\build-test-sens.bat'
data = BAT.replace('\n', '\r\n').encode('gbk')
with open(path, 'wb') as f:
    f.write(data)
print('wrote', path, len(data), 'bytes (GBK, CRLF)')
