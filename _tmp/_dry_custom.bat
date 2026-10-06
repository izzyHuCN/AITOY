@echo off
REM  自动生成：ESP-Spot测试菜单.bat 的 :level_row/:level_load/:level_pick/:level_custom 原样拷贝。
REM  只为干跑第 15 项 4 号「自定义阈值」那条路（管道喂输入，见 _tmp\_run_custom_dry.sh）。
setlocal enabledelayedexpansion
set "HERE=C:\AITOY\"
goto :level_pick

:level_row
rem  按 tag（例如 v2）或按编号（例如 2）从真源取一行 -> LV* 变量
rem  找不到就 LV* 全空（调用方自己决定怎么办，绝不猜一个默认档）
set "LVSEL="
set "LVTAG="
set "LVTH="
set "LVTX="
set "LVSENS="
set "LVDIR="
set "LVSDK="
set "LVTITLE="
if not exist "%HERE%tools\touch-levels.txt" exit /b 0
for /f "usebackq tokens=1-8 delims=|" %%a in (`findstr /r "^[0-9]" "%HERE%tools\touch-levels.txt"`) do (
    set "LVMATCH="
    if "%%a"=="%~1" set "LVMATCH=1"
    if /i "%%b"=="%~1" set "LVMATCH=1"
    if defined LVMATCH (
        set "LVSEL=%%a"
        set "LVTAG=%%b"
        set "LVTH=%%c"
        set "LVTX=%%d"
        set "LVSENS=%%e"
        set "LVDIR=%%f"
        set "LVSDK=%%g"
        set "LVTITLE=%%h"
    )
)
exit /b 0

:level_load
rem  读 C:\AITOY\_tmp\touch-level.txt（第 15 项写的本次档位）-> LV* 变量
rem  文件不在 / 读不到 -> LV* 全空（调用方自己决定；第 15/16/14 项那条路会退回默认 v1）
set "LVSEL="
set "LVTAG="
set "LVTH="
set "LVTX="
set "LVSENS="
set "LVDIR="
set "LVSDK="
set "LVTITLE="
if not exist "C:\AITOY\_tmp\touch-level.txt" exit /b 0
for /f "usebackq tokens=1,* delims==" %%a in ("C:\AITOY\_tmp\touch-level.txt") do (
    if /i "%%a"=="sel" set "LVSEL=%%b"
    if /i "%%a"=="tag" set "LVTAG=%%b"
    if /i "%%a"=="threshold" set "LVTH=%%b"
    if /i "%%a"=="threshold_text" set "LVTX=%%b"
    if /i "%%a"=="sens_level" set "LVSENS=%%b"
    if /i "%%a"=="builddir" set "LVDIR=%%b"
    if /i "%%a"=="sdkconfig" set "LVSDK=%%b"
    if /i "%%a"=="title" set "LVTITLE=%%b"
)
exit /b 0

:level_pick
rem  第 15 项的选档：打印真源表 -> set /p -> 落盘 _tmp\touch-level.txt
rem  1/2/3/5 = 真源表里的档；4 = 自定义阈值（当场填数 -> 生成 sdkconfig.console-test-custom）
rem  表里没有的编号 -> 提示后按默认 1 = v1（默认档只在这里写一次）
set "LVFILE=C:\AITOY\_tmp\touch-level.txt"
set "CUSTOMBASE=%HERE%esp-spot\example\xiaozhi_wakeword_up\sdkconfig.console-test-v1"
set "CUSTOMSDK=%HERE%esp-spot\example\xiaozhi_wakeword_up\sdkconfig.console-test-custom"
echo ------------------------------------------------------------
echo   选档（回车 = 1 = v1 微调档，本次主推；表 = tools\touch-levels.txt 唯一真源）
echo ------------------------------------------------------------
for /f "usebackq tokens=1-8 delims=|" %%a in (`findstr /r "^[0-9]" "%HERE%tools\touch-levels.txt"`) do echo     %%a 号  %%b   阈值 %%c   sens level %%e   产物 %%f\
echo     4 = 自定义阈值（输入 0.030~0.060 之间的小数，例如 0.05）
set /p LVSEL=请输入档位编号后回车（1/2/3/5，4=自定义，直接回车=1）: 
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
    echo   [失败] 档位表 tools\touch-levels.txt 读不到 / 默认档也取不到 —— 修好它再跑第 15 项。
    exit /b 1
)
echo   本次档位：!LVSEL! 号 = !LVTAG!   阈值 !LVTH!   sens level !LVSENS!   产物 !LVDIR!\
if not exist "C:\AITOY\_tmp\" mkdir "C:\AITOY\_tmp" >nul 2>nul
> "!LVFILE!" echo # written by ESP-Spot test menu item 15 - the touch level in use. ASCII only.
>>"!LVFILE!" echo sel=!LVSEL!
>>"!LVFILE!" echo tag=!LVTAG!
>>"!LVFILE!" echo threshold=!LVTH!
>>"!LVFILE!" echo threshold_text=!LVTX!
>>"!LVFILE!" echo sens_level=!LVSENS!
>>"!LVFILE!" echo builddir=!LVDIR!
>>"!LVFILE!" echo sdkconfig=!LVSDK!
>>"!LVFILE!" echo title=!LVTITLE!
>>"!LVFILE!" echo burner=build-test-sens.bat !LVTAG!
for /f "usebackq tokens=*" %%t in (`powershell -NoProfile -Command "Get-Date -Format 'yyyy-MM-dd HH:mm:ss'"`) do >>"!LVFILE!" echo when=%%t
echo   档位已记录：!LVFILE!（第 16 项验收读它的**阈值数值**，与串口日志里的同一行比对）
exit /b 0

:level_custom
rem  第 15 项 4 号选项：自定义阈值（当场填数）。这样以后微调不用再改代码。
rem  流程：填数 -> 校验（0.005~0.060 的小数）-> 生成 sdkconfig.console-test-custom
rem        -> 写 _tmp\touch-level.txt -> 回到第 15 项主流程，照原流程编译 + 烧录。
rem  底子 = sdkconfig.console-test-v1：只换触摸阈值与档位标号，摇晃沿用 v1 的"轻微降敏"，
rem  这样它与 v1 只差一个变量，A/B 才比得清。
rem  校验不过 => 中文提示 + 回到选档，不生成、不编译、不烧（绝不拿没验过的数去编）。
set "CUSTOMRAW="
set /p CUSTOMRAW=请输入自定义阈值（0.030~0.060 之间的小数，例如 0.05）: 
set "CVST="
set "CMILLI="
set "CTEXT="
for /f "usebackq tokens=1-3 delims=|" %%a in (`powershell -NoProfile -ExecutionPolicy Bypass -Command "$s=$env:CUSTOMRAW; $v=0.0; if([string]::IsNullOrWhiteSpace($s)){ Write-Output 'BAD|notnum|' } elseif(-not [double]::TryParse($s,[ref]$v)){ Write-Output 'BAD|notnum|' } elseif($v -lt 0.005 -or $v -gt 0.06){ Write-Output 'BAD|range|' } else { $m=[int][math]::Round($v*1000); Write-Output ('OK|'+$m+'|'+([double]$m/1000).ToString('0.000')) }"`) do (
    set "CVST=%%a"
    set "CMILLI=%%b"
    set "CTEXT=%%c"
)
if not "!CVST!"=="OK" (
    echo.
    echo   [提示] 输入「!CUSTOMRAW!」不是 0.005~0.060 之间的小数 —— 不编译、不烧录，回到选档。
    echo          合法例子：0.05（= v1 那个值）/ 0.045 / 0.055；小数点是英文句点。
    echo          下限 0.005 很灵、容易误触发；上限 0.060 = 生产基线。
    echo.
    set "LVSEL="
    goto :level_pick
)
echo   自定义阈值：!CTEXT!（milli=!CMILLI!）
echo   正在生成 sdkconfig.console-test-custom（底子 sdkconfig.console-test-v1，只改触摸阈值 + 档位标号）...
set "GENRC="
for /f "usebackq tokens=*" %%r in (`powershell -NoProfile -ExecutionPolicy Bypass -Command "$src='%CUSTOMBASE%'; $dst='%CUSTOMSDK%'; $m=!CMILLI!; $out=New-Object System.Collections.ArrayList; $n=0; foreach($l in [System.IO.File]::ReadAllLines($src)){ if($l.StartsWith('CONFIG_ESP_SPOT_TOUCH_THRESHOLD_MILLI=')){ [void]$out.Add('CONFIG_ESP_SPOT_TOUCH_THRESHOLD_MILLI='+$m); $n=$n+1 } elseif($l.StartsWith('CONFIG_ESP_SPOT_TOUCH_SENS_LEVEL=')){ [void]$out.Add('CONFIG_ESP_SPOT_TOUCH_SENS_LEVEL=8') } else { [void]$out.Add($l) } }; if($n -eq 0){ [void]$out.Add('CONFIG_ESP_SPOT_TOUCH_THRESHOLD_MILLI='+$m) }; [System.IO.File]::WriteAllText($dst, (($out -join [Environment]::NewLine) + [Environment]::NewLine), (New-Object System.Text.UTF8Encoding($false))); if($n -eq 0){ Write-Output 'OK-APPENDED' } else { Write-Output 'OK' }"`) do set "GENRC=%%r"
if "!GENRC!"=="OK" goto :level_custom_ok
if "!GENRC!"=="OK-APPENDED" goto :level_custom_ok
echo   [失败] sdkconfig 没生成成（回读 !GENRC!）—— 看 %CUSTOMBASE% 在不在；不编译、不烧。
exit /b 1
:level_custom_ok
echo   [OK] 已生成：%CUSTOMSDK%（CONFIG_ESP_SPOT_TOUCH_THRESHOLD_MILLI=!CMILLI!，SENS_LEVEL=8）
set "LVSEL=4"
set "LVTAG=custom"
set "LVTH=!CTEXT!"
set "LVTX=!CTEXT!"
set "LVSENS=8"
set "LVDIR=build-test-custom"
set "LVSDK=sdkconfig.console-test-custom"
set "LVTITLE=custom threshold typed in item 15 (v1 sdkconfig, touch threshold replaced)"
if not exist "C:\AITOY\_tmp\" mkdir "C:\AITOY\_tmp" >nul 2>nul
> "!LVFILE!" echo # written by ESP-Spot test menu item 15 - the touch level in use. ASCII only.
>>"!LVFILE!" echo # tag=custom = the threshold was typed by the user (choice 4), not from the table.
>>"!LVFILE!" echo sel=!LVSEL!
>>"!LVFILE!" echo tag=!LVTAG!
>>"!LVFILE!" echo threshold=!LVTH!
>>"!LVFILE!" echo threshold_text=!LVTX!
>>"!LVFILE!" echo threshold_milli=!CMILLI!
>>"!LVFILE!" echo sens_level=!LVSENS!
>>"!LVFILE!" echo builddir=!LVDIR!
>>"!LVFILE!" echo sdkconfig=!LVSDK!
>>"!LVFILE!" echo title=!LVTITLE!
>>"!LVFILE!" echo burner=build-test-sens.bat custom
for /f "usebackq tokens=*" %%t in (`powershell -NoProfile -Command "Get-Date -Format 'yyyy-MM-dd HH:mm:ss'"`) do >>"!LVFILE!" echo when=%%t
echo   自定义档已记录：!LVFILE!（阈值 !CTEXT!；第 16 项按这个**数值**验收，容差 0.001）
echo   产物目录 build-test-custom\ —— 下一步照原流程编译 + 烧录。
exit /b 0

:dry_done
echo.
echo [dry] 干跑壳子结束
exit /b 0
