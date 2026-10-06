# -*- coding: utf-8 -*-
# v1b edits for ESP-Spot测试菜单.bat (GBK + CRLF).
#   1) item 15 default = 7 (v1b), and the playback volume is recorded into _tmp\touch-level.txt
#   2) the custom-threshold choice now generates its sdkconfig from v1b's (volume 100 + v1b shake)
#   3) texts updated (item 15 / 16 / 14 + the fallback default)
import sys

p = r'C:\AITOY\ESP-Spot测试菜单.bat'
t = open(p, 'rb').read().decode('gbk')


def J(s):
    return s.replace('\n', '\r\n')


pairs = []

# ---- 1) :level_row / :level_load gain the volume variables + new :level_volume ----
pairs.append((
"""set "LVDIR="
set "LVSDK="
set "LVTITLE="
if not exist "%HERE%tools\\touch-levels.txt" exit /b 0""",
"""set "LVDIR="
set "LVSDK="
set "LVTITLE="
set "LVVOL="
set "LVVOLPIN="
set "LVVOLWHY="
if not exist "%HERE%tools\\touch-levels.txt" exit /b 0"""))

pairs.append((
"""set "LVDIR="
set "LVSDK="
set "LVTITLE="
if not exist "C:\\AITOY\\_tmp\\touch-level.txt" exit /b 0
for /f "usebackq tokens=1,* delims==" %%a in ("C:\\AITOY\\_tmp\\touch-level.txt") do (
    if /i "%%a"=="sel" set "LVSEL=%%b"
    if /i "%%a"=="tag" set "LVTAG=%%b"
    if /i "%%a"=="threshold" set "LVTH=%%b"
    if /i "%%a"=="threshold_text" set "LVTX=%%b"
    if /i "%%a"=="sens_level" set "LVSENS=%%b"
    if /i "%%a"=="builddir" set "LVDIR=%%b"
    if /i "%%a"=="sdkconfig" set "LVSDK=%%b"
    if /i "%%a"=="title" set "LVTITLE=%%b"
)
exit /b 0""",
"""set "LVDIR="
set "LVSDK="
set "LVTITLE="
set "LVVOL="
set "LVVOLPIN="
set "LVVOLWHY="
if not exist "C:\\AITOY\\_tmp\\touch-level.txt" exit /b 0
for /f "usebackq tokens=1,* delims==" %%a in ("C:\\AITOY\\_tmp\\touch-level.txt") do (
    if /i "%%a"=="sel" set "LVSEL=%%b"
    if /i "%%a"=="tag" set "LVTAG=%%b"
    if /i "%%a"=="threshold" set "LVTH=%%b"
    if /i "%%a"=="threshold_text" set "LVTX=%%b"
    if /i "%%a"=="sens_level" set "LVSENS=%%b"
    if /i "%%a"=="builddir" set "LVDIR=%%b"
    if /i "%%a"=="sdkconfig" set "LVSDK=%%b"
    if /i "%%a"=="title" set "LVTITLE=%%b"
    if /i "%%a"=="volume" set "LVVOL=%%b"
    if /i "%%a"=="volume_pin" set "LVVOLPIN=%%b"
)
exit /b 0

:level_volume
rem  取"这一档的**播放音量**"（三层音量里的第 1 层，0~100 那个数）。
rem  读的就是它那份 sdkconfig —— 真正被编进固件的是那个文件：
rem    CONFIG_ESP_SPOT_OUTPUT_VOLUME=NN  -> LVVOL=NN
rem    没有这个符号                      -> LVVOL=70（config.h 的 fallback = 生产现值）
rem    CONFIG_ESP_SPOT_OUTPUT_VOLUME_PIN=y -> LVVOLPIN=1（开机压过 NVS 旧值）
rem  档位表的字段固定是 8 个，音量不进表；本子程序与 build-test-sens.bat 该档的
rem  set VOLUME= 由 tools\\check-touch-levels.ps1 逐档对账（"拉满档其实没拉满"要拦住）。
set "LVVOL="
set "LVVOLPIN="
set "LVVOLWHY="
if not defined LVSDK exit /b 0
set "LVVOLFILE=%HERE%esp-spot\\example\\xiaozhi_wakeword_up\\!LVSDK!"
if not exist "!LVVOLFILE!" (
    set "LVVOLWHY=该档的 sdkconfig 不在：!LVVOLFILE!"
    exit /b 0
)
set "LVVOL=70"
for /f "usebackq tokens=1,* delims==" %%a in (`findstr /b /c:"CONFIG_ESP_SPOT_OUTPUT_VOLUME=" "!LVVOLFILE!"`) do set "LVVOL=%%b"
set "LVVOLPIN=0"
findstr /b /c:"CONFIG_ESP_SPOT_OUTPUT_VOLUME_PIN=y" "!LVVOLFILE!" >nul 2>nul
if not errorlevel 1 set "LVVOLPIN=1"
exit /b 0"""))

# ---- 2) :level_pick: default 7 = v1b + volume recorded ----
pairs.append((
"""set "CUSTOMBASE=%HERE%esp-spot\\example\\xiaozhi_wakeword_up\\sdkconfig.console-test-v1\"""",
"""set "CUSTOMBASE=%HERE%esp-spot\\example\\xiaozhi_wakeword_up\\sdkconfig.console-test-v1b\""""))

pairs.append((
"""echo   选档（回车 = 1 = v1 微调档，本次主推；表 = tools\\touch-levels.txt 唯一真源）
echo ------------------------------------------------------------
for /f "usebackq tokens=1-8 delims=|" %%a in (`findstr /r "^[0-9]" "%HERE%tools\\touch-levels.txt"`) do echo     %%a 号  %%b   阈值 %%c   sens level %%e   产物 %%f\\
echo     4 = 自定义阈值（输入 0.030~0.060 之间的小数，例如 0.05）
set /p LVSEL=请输入档位编号后回车（1/2/3/5/6，4=自定义，6=loud 音量拉满，直接回车=1）: 
if not defined LVSEL set "LVSEL=1"
if "!LVSEL!"=="" set "LVSEL=1"
if "!LVSEL!"=="4" goto :level_custom
call :level_row !LVSEL!
if not defined LVTAG (
    echo   [提示] "!LVSEL!" 不在档位表里 —— 按默认 1 = v1 处理。
    set "LVSEL=1"
    call :level_row 1
)
if not defined LVTAG (
    echo   [失败] 档位表 tools\\touch-levels.txt 读不到 / 默认档也取不到 —— 修好它再跑第 15 项。
    exit /b 1
)
echo   本次档位：!LVSEL! 号 = !LVTAG!   阈值 !LVTH!   sens level !LVSENS!   产物 !LVDIR!\\""",
"""echo   选档（回车 = 7 = v1b 定稿档，本次真机定稿；表 = tools\\touch-levels.txt 唯一真源）
echo ------------------------------------------------------------
for /f "usebackq tokens=1-8 delims=|" %%a in (`findstr /r "^[0-9]" "%HERE%tools\\touch-levels.txt"`) do echo     %%a 号  %%b   阈值 %%c   sens level %%e   产物 %%f\\
echo     4 = 自定义阈值（输入 0.030~0.060 之间的小数，例如 0.05）
set /p LVSEL=请输入档位编号后回车（7/1/2/3/5/6，4=自定义，直接回车=7=v1b 定稿）: 
if not defined LVSEL set "LVSEL=7"
if "!LVSEL!"=="" set "LVSEL=7"
if "!LVSEL!"=="4" goto :level_custom
call :level_row !LVSEL!
if not defined LVTAG (
    echo   [提示] "!LVSEL!" 不在档位表里 —— 按默认 7 = v1b 定稿档处理。
    set "LVSEL=7"
    call :level_row 7
)
if not defined LVTAG (
    echo   [失败] 档位表 tools\\touch-levels.txt 读不到 / 默认档也取不到 —— 修好它再跑第 15 项。
    exit /b 1
)
call :level_volume
echo   本次档位：!LVSEL! 号 = !LVTAG!   阈值 !LVTH!   sens level !LVSENS!   产物 !LVDIR!\\
echo   播放音量：!LVVOL! / 100（第 1 层；pin=!LVVOLPIN!。2/3 层见上面说明，本项不动）
if defined LVVOLWHY echo   [提示] !LVVOLWHY!"""))

pairs.append((
""">>"!LVFILE!" echo builddir=!LVDIR!
>>"!LVFILE!" echo sdkconfig=!LVSDK!
>>"!LVFILE!" echo title=!LVTITLE!
>>"!LVFILE!" echo burner=build-test-sens.bat !LVTAG!
for /f "usebackq tokens=*" %%t in (`powershell -NoProfile -Command "Get-Date -Format 'yyyy-MM-dd HH:mm:ss'"`) do >>"!LVFILE!" echo when=%%t
echo   档位已记录：!LVFILE!（第 16 项验收读它的**阈值数值**，与串口日志里的同一行比对）
exit /b 0""",
""">>"!LVFILE!" echo builddir=!LVDIR!
>>"!LVFILE!" echo sdkconfig=!LVSDK!
>>"!LVFILE!" echo title=!LVTITLE!
>>"!LVFILE!" echo volume=!LVVOL!
>>"!LVFILE!" echo volume_pin=!LVVOLPIN!
>>"!LVFILE!" echo burner=build-test-sens.bat !LVTAG!
for /f "usebackq tokens=*" %%t in (`powershell -NoProfile -Command "Get-Date -Format 'yyyy-MM-dd HH:mm:ss'"`) do >>"!LVFILE!" echo when=%%t
echo   档位已记录：!LVFILE!（第 16 项验收读它的**阈值数值**与音量，与串口日志里的同一行比对）
echo   音量也记进去了：volume=!LVVOL! volume_pin=!LVVOLPIN!（第 1 层 0~100；第 16 项只记录、不参与 PASS/FAIL）
exit /b 0"""))

for i, (a, b) in enumerate(pairs, 1):
    a2, b2 = J(a), J(b)
    n = t.count(a2)
    if n != 1:
        print('FAIL pair %d count=%d : %r' % (i, n, a2[:80]))
        sys.exit(1)
    t = t.replace(a2, b2)

open(p, 'wb').write(t.encode('gbk'))
print('menu part-1 OK, pairs: %d' % len(pairs))
