# -*- coding: utf-8 -*-
# v1b edits for ESP-Spot测试菜单.bat - part 2 (texts + custom path + fallbacks).
import sys

p = r'C:\AITOY\ESP-Spot测试菜单.bat'
t = open(p, 'rb').read().decode('gbk')


def J(s):
    return s.replace('\n', '\r\n')


pairs = []

# ---- header comment: add the v1b entry ----
pairs.append((
"""REM  2026-09-29 晚追加 v1「微调档」（编号 1 ~ 16 与 0 仍然一个没动）：
REM    真机反馈：上次调得太猛 —— 触点太灵（0.035/0.020 一碰就亮）+ 摇晃太钝。
REM    所以 v1 每项只动一小步：触摸 0.06->0.05，摇晃 0.15g->0.20g / 40->50ms /
REM    60->55dps / 冷却 1s->1.5s / 峰值 1.8g->2.0g（shake 峰数与冷却不动），
REM    并成为第 15 项的默认档。档位表里 base 的编号从 1 挪到 5（1 让给 v1，4 给自定义）。""",
"""REM  2026-09-29 晚追加 v1「微调档」（编号 1 ~ 16 与 0 仍然一个没动）：
REM    真机反馈：上次调得太猛 —— 触点太灵（0.035/0.020 一碰就亮）+ 摇晃太钝。
REM    所以 v1 每项只动一小步：触摸 0.06->0.05，摇晃 0.15g->0.20g / 40->50ms /
REM    60->55dps / 冷却 1s->1.5s / 峰值 1.8g->2.0g（shake 峰数与冷却不动），
REM    并成为第 15 项的默认档。档位表里 base 的编号从 1 挪到 5（1 让给 v1，4 给自定义）。
REM
REM  2026-09-29 深夜追加 v1b「定稿档」（编号仍是 1 ~ 16 与 0，一个没动）：
REM    真机定稿口径：触摸 v1 的 0.050 "恰到好处"（一个字不动）；摇晃 v1 "又太钝了"，
REM    要"比一开始只低一点" -> 每项只往原始值靠一点点（0.18g/45ms/58dps/1.9g/3 峰/
REM    700ms/1.2s）；音量拉到最大 -> 第 1 层播放音量 100（开机压过 NVS 旧值）。
REM    档位表编号 7，**第 15 项的默认档改成它**（回车即选 v1b，不再回车选 v1）；
REM    第 15 项现在还会把音量写进 _tmp\\touch-level.txt（第 16 项只记录、不判 PASS/FAIL）；
REM    4 号"自定义阈值"的底子也从 v1 换成 v1b（所以自定义档自带 v1b 的摇晃值 + 音量 100）。"""))

# ---- :level_pick comment ----
pairs.append((
"""rem  1/2/3/5 = 真源表里的档；4 = 自定义阈值（当场填数 -> 生成 sdkconfig.console-test-custom）
rem  表里没有的编号 -> 提示后按默认 1 = v1（默认档只在这里写一次）""",
"""rem  1/2/3/5/6/7 = 真源表里的档（7 = v1b 定稿档）；4 = 自定义阈值（当场填数 ->
rem  生成 sdkconfig.console-test-custom）。表里没有的编号 -> 提示后按默认 7 = v1b
rem  （默认档只在这里写一次）。选完顺便把该档的**播放音量**（第 1 层）也读出来、
rem  一起写进 _tmp\\touch-level.txt —— 第 16 项验收记录要用它（只记录、不判 PASS/FAIL）。"""))

# ---- :level_custom comments ----
pairs.append((
"""rem  底子 = sdkconfig.console-test-v1：只换触摸阈值与档位标号，摇晃沿用 v1 的"轻微降敏"，
rem  这样它与 v1 只差一个变量，A/B 才比得清。""",
"""rem  底子 = sdkconfig.console-test-v1b（2026-09-29 深夜起）：只换触摸阈值与档位标号，
rem  摇晃沿用 v1b 的"只比原始低一点点"那套、音量也沿用 v1b 的 100（第 1 层拉满），
rem  这样它与 v1b 只差一个变量（阈值），A/B 才比得清。"""))

pairs.append((
"""echo   正在生成 sdkconfig.console-test-custom（底子 sdkconfig.console-test-v1，只改触摸阈值 + 档位标号）...""",
"""echo   正在生成 sdkconfig.console-test-custom（底子 sdkconfig.console-test-v1b，只改触摸阈值 + 档位标号）..."""))

# ---- :level_custom_ok: record the volume too ----
pairs.append((
"""set "LVSDK=sdkconfig.console-test-custom"
set "LVTITLE=custom threshold typed in item 15 (v1 sdkconfig, touch threshold replaced)"
if not exist "C:\\AITOY\\_tmp\\" mkdir "C:\\AITOY\\_tmp" >nul 2>nul""",
"""set "LVSDK=sdkconfig.console-test-custom"
set "LVTITLE=custom threshold typed in item 15 (v1b sdkconfig, touch threshold replaced)"
call :level_volume
if not exist "C:\\AITOY\\_tmp\\" mkdir "C:\\AITOY\\_tmp" >nul 2>nul"""))

pairs.append((
""">>"!LVFILE!" echo sdkconfig=!LVSDK!
>>"!LVFILE!" echo title=!LVTITLE!
>>"!LVFILE!" echo burner=build-test-sens.bat custom
for /f "usebackq tokens=*" %%t in (`powershell -NoProfile -Command "Get-Date -Format 'yyyy-MM-dd HH:mm:ss'"`) do >>"!LVFILE!" echo when=%%t
echo   自定义档已记录：!LVFILE!（阈值 !CTEXT!；第 16 项按这个**数值**验收，容差 0.001）""",
""">>"!LVFILE!" echo sdkconfig=!LVSDK!
>>"!LVFILE!" echo title=!LVTITLE!
>>"!LVFILE!" echo volume=!LVVOL!
>>"!LVFILE!" echo volume_pin=!LVVOLPIN!
>>"!LVFILE!" echo burner=build-test-sens.bat custom
for /f "usebackq tokens=*" %%t in (`powershell -NoProfile -Command "Get-Date -Format 'yyyy-MM-dd HH:mm:ss'"`) do >>"!LVFILE!" echo when=%%t
echo   自定义档已记录：!LVFILE!（阈值 !CTEXT!；第 16 项按这个**数值**验收，容差 0.001）
echo   音量也记进去了：volume=!LVVOL! volume_pin=!LVVOLPIN!（底子 = v1b 那份，第 1 层拉满）"""))

# ---- item 15 screen ----
pairs.append((
"""echo     0. 选档：1 = v1 微调档 0.050（本次主推）｜ 2 = v2 0.035（上次，偏猛）｜ 3 = v2s 0.020
echo              5 = base 基线 0.060 ｜ 4 = 自定义阈值（当场填 0.005~0.060 的小数）
echo              6 = loud 音量拉满档：触摸/摇晃/映射与 v1 一模一样（阈值 0.050），
echo                  只把**第 1 层播放音量**从默认 70 拉到 100（开机压过 NVS 旧值）。
echo                  想更响只有这一条路：第 2 层（codec/功放模拟基准）与第 3 层
echo                  （音频文件自身的 -18 LUFS）在本档里一个字都没动。""",
"""echo     0. 选档（回车 = 7 = v1b 定稿档）：
echo              7 = v1b 定稿：触摸 0.050（= v1，真机"恰到好处"，不动）+ 摇晃只比原始
echo                  低一点点（0.18g/45ms/58dps/1.9g/3 峰/700ms/1.2s）+ 播放音量 100
echo              1 = v1 0.050（上一版，摇晃偏钝）｜ 2 = v2 0.035（偏猛）｜ 3 = v2s 0.020
echo              5 = base 基线 0.060 ｜ 4 = 自定义阈值（当场填 0.005~0.060 的小数）
echo              6 = loud：触摸/摇晃与 v1 一模一样（阈值 0.050），只把**第 1 层播放音量**
echo                  从默认 70 拉到 100（开机压过 NVS 旧值）—— v1b 已经含了音量 100，
echo                  这一档留着只作对照。想更响只有这一条路（第 1 层 0~100）；
echo                  第 2 层（codec/功放模拟基准）与第 3 层（音频文件自身的 -18 LUFS）
echo                  一个字都没动，见下面的三条说明。"""))

pairs.append((
"""echo   [说明] v1 = 只比基线低一小步（0.06 -> 0.05）+ 摇晃轻微降敏（0.15g -> 0.20g ...）；
echo          v2/v2s 是上次调得太猛的那两份（0.035 / 0.020 + 成倍降敏），留作对照。
echo          选 4 自定义：当场填阈值，摇晃沿用 v1 那份 —— 只差一个变量，A/B 才比得清。
echo   [说明] 每个档位编到自己的目录（build-test-v1 / -v2 / -v2s / -v0 / -custom / -loud），四个生产目录
echo          build / build-en / build-console / build-console-en 一个字节都不动；其他行为不变。""",
"""echo   [说明] v1b（定稿）= 触摸用 v1 的 0.050 + 摇晃"比一开始只低一点点" + 播放音量 100；
echo          v1 = 只比基线低一小步（0.06 -> 0.05）+ 摇晃轻微降敏（0.15g -> 0.20g ...）；
echo          v2/v2s 是上次调得太猛的那两份（0.035 / 0.020 + 成倍降敏），留作对照。
echo          选 4 自定义：当场填阈值，摇晃/音量沿用 v1b 那份 —— 只差一个变量，A/B 才比得清。
echo   [音量] 三层音量旋钮，本项只管第 1 层（0~100 那个数；v1b/loud/自定义 = 100 拉满）：
echo            第 1 层 = 播放音量电平（NVS audio/output_volume，开机日志 "audio volume:"）
echo            第 2 层 = codec/功放模拟基准（ES8311 pa 5.0V / dac 3.3V -> -3.6dB 固定增益）
echo            第 3 层 = 音频文件自身的响度（-18 LUFS，doll-voice 那边，别单改）
echo   [说明] 每个档位编到自己的目录（build-test-v1b / -v1 / -v2 / -v2s / -v0 / -custom / -loud），
echo          四个生产目录 build / build-en / build-console / build-console-en 一个字节都不动。"""))

# ---- item 15 runner: fallback + volume line ----
pairs.append((
"""if not defined LVTAG (
    echo   [提示] 没有 _tmp\\touch-level.txt（第 15 项没选档？）—— 按默认 1 = v1 处理。
    call :level_row v1
    call :level_row v2
)""",
"""if not defined LVTAG (
    echo   [提示] 没有 _tmp\\touch-level.txt（第 15 项没选档？）—— 按默认 7 = v1b 处理。
    call :level_row v1b
)
call :level_volume"""))

pairs.append((
"""echo   档位：!LVTAG!（第 !LVSEL! 号）  阈值 !LVTH!  sens level !LVSENS!  产物 !LVDIR!\\
echo   档位记录：C:\\AITOY\\_tmp\\touch-level.txt（第 16 项按它验收）""",
"""echo   档位：!LVTAG!（第 !LVSEL! 号）  阈值 !LVTH!  sens level !LVSENS!  产物 !LVDIR!\\
echo   播放音量：!LVVOL! / 100（第 1 层；pin=!LVVOLPIN!）
echo   档位记录：C:\\AITOY\\_tmp\\touch-level.txt（第 16 项按它验收）"""))

# ---- item 16 screen ----
pairs.append((
"""call :level_load
if defined LVTAG (
    echo   本次档位（第 15 项记录）：!LVTAG!  阈值 !LVTH!  sens level !LVSENS!
) else (
    echo   本次档位：第 15 项还没记录（没有 _tmp\\touch-level.txt）—— 验收脚本按默认 v1 判定。
)""",
"""call :level_load
if defined LVTAG (
    call :level_volume
    echo   本次档位（第 15 项记录）：!LVTAG!  阈值 !LVTH!  sens level !LVSENS!
    echo   本次音量（第 15 项记录）：!LVVOL! / 100（第 1 层；pin=!LVVOLPIN!。只记录、不参与 PASS/FAIL）
) else (
    call :level_row v1b
    call :level_volume
    echo   本次档位：第 15 项还没记录（没有 _tmp\\touch-level.txt）—— 验收脚本按默认 v1b 判定。
    echo             默认 v1b 的音量：!LVVOL! / 100（第 1 层）
)"""))

# ---- item 14 screen ----
pairs.append((
"""        ^(自定义档填的数不在上面 6 列里时，就近拿 L2=0.050 那一列比大小^)
) else (
    echo     第 15 项还没记录档位（没有 _tmp\\touch-level.txt）—— 先跑第 15 项选档，
    echo     或按默认 v1 = 0.050 只看 L2 那一列。
)""",
"""        ^(自定义档填的数不在上面 6 列里时，就近拿 L2=0.050 那一列比大小^)
    echo     本档音量（第 1 层）= !LVVOL! / 100（读数固件与娃娃无关，这里只作记录）
) else (
    echo     第 15 项还没记录档位（没有 _tmp\\touch-level.txt）—— 先跑第 15 项选档，
    echo     或按默认 v1b = 0.050 只看 L2 那一列。
)"""))

pairs.append((
"""echo   [提醒] 读数表这版是 6 列：L2=0.050 是 v1（本次主推）、L3=0.035 是 v2、L6=0.020 是 v2s。""",
"""echo   [提醒] 读数表这版是 6 列：L2=0.050 是 v1b/v1（定稿）、L3=0.035 是 v2、L6=0.020 是 v2s。"""))

# ---- main menu item 15 line ----
pairs.append((
"""echo   15. 玩偶触摸测试              （santa·zh + 测试映射固件：选档 v1/v2/v2s/基线/自定义 + 圣诞包 + 绑 ag_santa_zh）""",
"""echo   15. 玩偶触摸测试              （santa·zh + 测试映射固件：选档 v1b定稿/v1/v2/v2s/基线/自定义 + 圣诞包 + 绑 ag_santa_zh）"""))

for i, (a, b) in enumerate(pairs, 1):
    a2, b2 = J(a), J(b)
    n = t.count(a2)
    if n != 1:
        print('FAIL pair %d count=%d : %r' % (i, n, a2[:90]))
        sys.exit(1)
    t = t.replace(a2, b2)

open(p, 'wb').write(t.encode('gbk'))
print('menu part-2 OK, pairs: %d' % len(pairs))
