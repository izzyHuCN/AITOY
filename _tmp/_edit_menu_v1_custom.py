# -*- coding: utf-8 -*-
"""ESP-Spot测试菜单.bat：第 15 项加 4 号"自定义阈值"、默认档 v2 -> v1、说明同步。
   GBK + CRLF；编号 1~16 与 0 一个不动。按行定位（不靠整块长锚点）。"""
import io

P = r"C:\AITOY\ESP-Spot测试菜单.bat"
CR = "\r\n"
t = io.open(P, "r", encoding="gbk", newline="").read()
ls = t.split(CR)
orig = list(ls)

def find(sub, start=0, exact=False, first=False):
    """返回命中的行号（0 基）。first=True 取第一个命中（用于找结尾行）。"""
    hits = [i for i in range(start, len(ls))
            if (ls[i] == sub if exact else (sub in ls[i]))]
    if first:
        assert hits, "find %r -> 0 hits" % sub[:40]
        return hits[0]
    assert len(hits) == 1, "find %r -> %d hits %r" % (sub[:40], len(hits), hits[:5])
    return hits[0]

def splice(first_sub, newtext, last_sub=None, exact=False):
    """把 [first_sub .. last_sub] 这几行换成 newtext（多行用 \n 分隔）。"""
    i = find(first_sub, exact=exact)
    j = find(last_sub, start=i, exact=exact, first=True) if last_sub else i
    ls[i:j+1] = newtext.split("\n")
    return i

def nl(s):
    return s.split("\n")

# ============ 1) 文件头注释 ============
splice("真机反馈：隔毛绒摸不动（偏钝）", "\n".join([
 r"REM    真机反馈：隔毛绒摸不动（偏钝）+ 摇晃太容易触发。于是有了 v2(0.035) / v2s(0.020)",
 r"REM    两档（都带摇晃降敏），以及一份**唯一**的档位表 C:\AITOY\tools\touch-levels.txt：",
 r"REM      第 15 项按它选档（回车默认 1=v1），选择写到 C:\AITOY\_tmp\touch-level.txt；",
 r"REM      第 15 项 4 号选项 = 自定义阈值：当场填一个数 -> 生成 sdkconfig.console-test-custom",
 r"REM        -> 编到 build-test-custom\（底子 = v1 那份，只换触摸阈值 + 档位标号）；",
 r"REM      第 16 项读那个文件 + 与串口日志里 touch sensitivity: threshold= 的**数值**比对",
 r"REM        （容差 0.001；自定义档没有档位号可比，所以按数值判），并把 motion desense",
 r"REM        那行抄进验收记录；两边一致才算过；",
 r"REM      第 14 项读数前把「本次档 + 各档阈值」打出来（避免看错列下结论）；",
 r"REM      tools\check-touch-levels.ps1 保证这四处 + sdkconfig + 读数固件永远一致。",
 r"REM    第 15 项现在烧的是 build-test-sens.bat v1|v2|v2s|base|custom（不再固定 build-test\）；",
 r"REM    那份 build-test\ 的 bin 是留着做对比的旧物，一个字都不动。",
 r"REM",
 r"REM  2026-09-29 晚追加 v1「微调档」（编号 1 ~ 16 与 0 仍然一个没动）：",
 r"REM    真机反馈：上次调得太猛 —— 触点太灵（0.035/0.020 一碰就亮）+ 摇晃太钝。",
 r"REM    所以 v1 每项只动一小步：触摸 0.06->0.05，摇晃 0.15g->0.20g / 40->50ms /",
 r"REM    60->55dps / 冷却 1s->1.5s / 峰值 1.8g->2.0g（shake 峰数与冷却不动），",
 r"REM    并成为第 15 项的默认档。档位表里 base 的编号从 1 挪到 5（1 让给 v1，4 给自定义）。",
]), last_sub="那份 build-test\\ 的 bin 是留着做对比的旧物")

# ============ 2) 主菜单第 15 项那一行 ============
splice("echo   15. 玩偶触摸测试",
 r"echo   15. 玩偶触摸测试              （santa·zh + 测试映射固件：选档 v1/v2/v2s/基线/自定义 + 圣诞包 + 绑 ag_santa_zh）")

# ============ 3) 第 15 项界面 ============
splice("echo     0. 选档：1 = 基线0.06", "\n".join([
 r"echo     0. 选档：1 = v1 微调档 0.050（本次主推）｜ 2 = v2 0.035（上次，偏猛）｜ 3 = v2s 0.020",
 r"echo              5 = base 基线 0.060 ｜ 4 = 自定义阈值（当场填 0.005~0.060 的小数）",
 r"echo        档位表来自 tools\touch-levels.txt（唯一真源），选择写到 _tmp\touch-level.txt",
]), last_sub="echo        档位表来自 tools\\touch-levels.txt（唯一真源）")

splice("echo   [说明] v2/v2s 比基线多做两件事", "\n".join([
 r"echo   [说明] v1 = 只比基线低一小步（0.06 -> 0.05）+ 摇晃轻微降敏（0.15g -> 0.20g ...）；",
 r"echo          v2/v2s 是上次""调得太猛""的那两份（0.035 / 0.020 + 成倍降敏），留作对照。",
 r"echo          选 4 自定义：当场填阈值，摇晃沿用 v1 那份 —— 只差一个变量，A/B 才比得清。",
 r"echo   [说明] 每个档位编到自己的目录（build-test-v1 / -v2 / -v2s / -v0 / -custom），四个生产目录",
 r"echo          build / build-en / build-console / build-console-en 一个字节都不动；其他行为不变。",
]), last_sub="echo          build / build-en / build-console / build-console-en 一个字节都不动")

# ============ 4) :level_load 注释 ============
splice("rem  文件不在 / 读不到 -> LV* 全空",
 r"rem  文件不在 / 读不到 -> LV* 全空（调用方自己决定；第 15/16/14 项那条路会退回默认 v1）")

# ============ 5) :level_pick 整块重写（含 :level_custom）============
new_pick = r""":level_pick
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
exit /b 0"""
i = find(":level_pick", exact=True)
j = find("exit /b 0", start=i, exact=True, first=True)
ls[i:j+1] = new_pick.split("\n")

# ============ 6) 第 14 项读数 ============
splice("echo     L1=0.060   L2=0.035",
 r"echo     L1=0.060   L2=0.050   L3=0.035   L4=0.015   L5=0.008   L6=0.020")
splice("请只看阈值 !LVTX! 那一列，别的列只当对照", "\n".join([
 r"    echo     -^> 请只看阈值 !LVTX! 那一列，别的列只当对照",
 r"    echo        ^(自定义档填的数不在上面 6 列里时，就近拿 L2=0.050 那一列比大小^)",
]))
splice("或按默认 v2 = 0.035 只看 L2 那一列",
 r"    echo     或按默认 v1 = 0.050 只看 L2 那一列。")
splice("第 14 项这版读数表也把 0.020 加进候选列了",
 r"echo   [提醒] 读数表这版是 6 列：L2=0.050 是 v1（本次主推）、L3=0.035 是 v2、L6=0.020 是 v2s。")

# ============ 7) 第 16 项界面 ============
splice("本次档位：第 15 项还没记录（没有 _tmp\\touch-level.txt）—— 验收脚本按默认 v2 判定。",
 r"    echo   本次档位：第 15 项还没记录（没有 _tmp\touch-level.txt）—— 验收脚本按默认 v1 判定。")
splice("验收脚本会从串口日志 grep 同一行阈值串", "\n".join([
 r"echo   验收脚本会把上面这个**阈值数值**与串口日志里 touch sensitivity: threshold= 的数值比对",
 r"echo   （容差 0.001；自定义档没有档位号可比，所以按数值判），并把 motion desense 那行抄进记录（A1d）。",
]))
splice("1.5 判档位：串口日志里的 touch sensitivity: threshold= 与上面记录的档位一致",
 r"echo     1.5 判阈值（A1d）：串口日志里 touch sensitivity: threshold= 的数值 = 上面记录的阈值（容差 0.001）")
splice("echo   档位：没有 _tmp\\touch-level.txt —— 先跑第 15 项选档；脚本会按默认 v2 判。",
 r"    echo   档位：没有 _tmp\touch-level.txt —— 先跑第 15 项选档；脚本会按默认 v1 判。")

# ============ 8) 第 15 项子任务 ============
splice("没有 _tmp\\touch-level.txt（第 15 项没选档？）", "\n".join([
 r"    echo   [提示] 没有 _tmp\touch-level.txt（第 15 项没选档？）—— 按默认 1 = v1 处理。",
 r"    call :level_row v1",
]))
splice("echo                 touch sensitivity: threshold=!LVTX!", "\n".join([
 r"echo                 touch sensitivity: threshold=!LVTX! milli=... ^(sens level !LVSENS!^)",
 r"echo                 -^> 第 16 项按**阈值数值** !LVTH! 比对（容差 0.001）：文本若是 <unlisted> 也算过，",
 r"echo                    因为比的是数不是文本（自定义档填的数不一定是表里那 6 个之一）",
 r"echo                 motion desense: push_threshold_mg=... ^(v1=200 轻微 ｜ v2/v2s=300 ｜ base=150^)",
]), last_sub="echo                 motion desense: push_threshold_mg=300 ...")

# ============ 9) 第 16 项子任务的文件头注释 ============
splice("REM    退出码原样传出去：0=全 PASS", "\n".join([
 r"REM    退出码原样传出去：0=全 PASS / 1=有 FAIL / 2=无 FAIL 但有未观察到 / 3=串口认不到 / 4=脚本异常。",
 r"REM    A1d（2026-09-29 晚）：不再比「档位号」，改比**阈值数值**（期望值取自 _tmp\touch-level.txt，",
 r"REM    容差 0.001）—— 自定义档没有档位号，按号比会误判；同时把 motion desense 那行抄进验收记录。",
]))

assert ls != orig
io.open(P, "w", encoding="gbk", newline="").write(CR.join(ls))
b = io.open(P, "rb").read()
print("[ok] 菜单已改；gbk ok:", bool(b.decode("gbk")), "crlf", b.count(b"\r\n"), "lf", b.count(b"\n"))
