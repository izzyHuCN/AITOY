# -*- coding: utf-8 -*-
# 测试菜单：第 15 项支持选产品档、第 16 项从产品档读期望映射/角色/语言。
# 只动显示与"产品档"这条交接；编号 1~16 与 0 一个不动；保持 GBK + CRLF。
p = r'C:\AITOY\ESP-Spot测试菜单.bat'
t = open(p, 'rb').read().decode('gbk')
must_crlf = t.count('\r\n')
assert t.count('\n') == must_crlf, 'file is not CRLF'


def sub(old, new, tag):
    """精确替换一次；不匹配就报错（不猜）。"""
    global t
    n = t.count(old)
    if n != 1:
        raise SystemExit('ASSERT FAIL [%s]: matched %d times' % (tag, n))
    t = t.replace(old, new)
    print('  ok:', tag)


def subn(old, new, tag, count):
    global t
    n = t.count(old)
    if n != count:
        raise SystemExit('ASSERT FAIL [%s]: matched %d times (want %d)' % (tag, n, count))
    t = t.replace(old, new)
    print('  ok:', tag, 'x%d' % count)


# ===================================================================
# E1  头部说明：追加 2026-09-30 产品档这一段
# ===================================================================
sub(
    'REM    4 号"自定义阈值"的底子也从 v1 换成 v1b（所以自定义档自带 v1b 的摇晃值 + 音量 100）。\r\n'
    'REM =======================================================================\r\n',
    'REM    4 号"自定义阈值"的底子也从 v1 换成 v1b（所以自定义档自带 v1b 的摇晃值 + 音量 100）。\r\n'
    'REM\r\n'
    'REM  2026-09-30 追加「产品档」（编号 1 ~ 16 与 0 仍然一个没动）：\r\n'
    'REM    同一块板（同一套四个触摸引脚 IO3/IO9/IO13/IO14）装进不同产品里，四个触点答的台词\r\n'
    'REM    不一样（例：小熊 = 手/脚/肚子/头）。真源只有一份 C:\\AITOY\\tools\\touch-profiles.txt：\r\n'
    'REM      产品档 = 产品tag + 角色slug + 语言 + 档位tag + 四个引脚各自的触摸功能。\r\n'
    'REM    第 15 项开头先选**产品档**（回车 = santa 定稿档，行为与现网 build-test-v1b 一致），\r\n'
    'REM    选择写到 C:\\AITOY\\_tmp\\touch-profile.txt，然后照这份产品档做：\r\n'
    'REM      固件 build-test-profile.bat <产品tag> flash（走**真实映射**那条分支，不是老测试开关）\r\n'
    'REM      资源包 flash-assets.bat <角色slug> <语言>、云端绑定 ag_<角色>_<语言>\r\n'
    'REM    第 16 项从 _tmp\\touch-profile.txt 读**期望映射**与角色/语言（A1b/A3 不再写死\r\n'
    'REM    hand/foot），验收记录里写明 角色/语言/映射/档位/音量；阈值仍按 _tmp\\touch-level.txt\r\n'
    'REM    比**数值**（A1d，容差 0.001）。\r\n'
    'REM    tools\\check-profiles.ps1 保证 产品档表 <-> 生成器 <-> 档位表 <-> 角色表 四处一致。\r\n'
    'REM =======================================================================\r\n',
    'E1 header')

# ===================================================================
# E2  第 15 项界面：加"选产品档"，并把映射/资源包/绑定说成跟随产品档
# ===================================================================
sub(
    'echo   玩偶触摸测试：santa·zh + 测试映射固件（上壳前摸五个点）\r\n'
    'echo ============================================================\r\n'
    'echo.\r\n'
    'echo   这一项依次做四件事（第 0 步先选档；串口：!AITOY_PDESC!）：\r\n'
    'echo     0. 选档（回车 = 7 = v1b 定稿档）：\r\n',
    'echo   玩偶触摸测试：按产品档烧固件+资源包+云端绑定（上壳前摸五个点）\r\n'
    'echo ============================================================\r\n'
    'echo.\r\n'
    'echo   这一项依次做五件事（第 0 步先选**产品档**、再选档；串口：!AITOY_PDESC!）：\r\n'
    'echo     0a. 选产品档（回车 = santa 定稿档；表 = tools\\touch-profiles.txt 唯一真源）：\r\n'
    'echo         每一行 = 一款产品：产品tag / 角色 / 语言 / 档位 / 四个引脚答什么（例：小熊=\r\n'
    'echo         IO3 肚子 / IO9 头 / IO13 手 / IO14 脚）。选中的档写到 _tmp\\touch-profile.txt，\r\n'
    'echo         下面第 1~4 步（固件/资源包/绑定/身份卡）全部照它来；第 16 项按它验收。\r\n'
    'echo         回车 = santa（圣诞老人·中文，四个触点 = nose/hat/hand/foot，= 现网定稿档）。\r\n'
    'echo     0b. 选档（回车 = 7 = v1b 定稿档）：\r\n',
    'E2 item15 banner head')

sub(
    'echo     1. 编译并烧选中那一档的固件 —— 中文唤醒 + 智控台 + 触摸测试映射\r\n'
    'echo          IO13 肚子点  -^> hand_1 / hand_2   ^(点一下换下一条^)\r\n'
    'echo          IO14 脖子点  -^> foot_1 / foot_2   ^(点一下换下一条^)\r\n'
    'echo          IO3 鼻子点 ^(短按/长按^) / IO9 帽子点 / IO7 音乐点 —— 与生产一致\r\n'
    'echo     2. 烧 santa-zh-assets.bin 到资源分区（约 1 分钟）\r\n'
    'echo     3. 把云端绑定切到 ag_santa_zh\r\n'
    'echo     4. 打印身份卡（本地=圣诞老人·zh ｜ 云端=ag_santa_zh ｜ 唤醒词=sheng dan lao ren）\r\n',
    'echo     1. 编译并烧**产品档**固件（build-test-profile.bat ^<产品tag^> flash）—— 中文唤醒 +\r\n'
    'echo        智控台 + **真实映射**（开机会打 touch pads ready (profile): IO3=... )\r\n'
    'echo        触点答哪几条 clip 由产品档那一行说了算；santa 档 = IO13 肚子点 hand_1/2、\r\n'
    'echo        IO14 脖子点 foot_1/2、IO3 鼻子点 ^(短按 nose_1 / 长按 nose_long^)、IO9 帽子点 hat_1\r\n'
    'echo        （例：熊档 = IO3 肚子 belly_1..4 / IO9 头 head_1..2 / IO13 手 hand_1..2 / IO14 脚 foot_1..2）\r\n'
    'echo     2. 烧 <角色>-<语言>-assets.bin 到资源分区（约 1 分钟）\r\n'
    'echo     3. 把云端绑定切到 ag_<角色>_<语言>\r\n'
    'echo     4. 打印身份卡（本地 / 云端 / 唤醒词，全部来自产品档 + voices.json）\r\n',
    'E2 item15 banner steps')

sub(
    'call :level_pick\r\n'
    'if errorlevel 1 goto :menu\r\n'
    'call :gate_protected_mac\r\n',
    'call :profile_pick\r\n'
    'if errorlevel 1 goto :menu\r\n'
    'call :level_pick\r\n'
    'if errorlevel 1 goto :menu\r\n'
    'call :gate_protected_mac\r\n',
    'E2 item15 call profile_pick')

sub(
    'start "玩偶触摸测试 santa·zh 看这个窗口" cmd /c "%HERE%ESP-Spot测试菜单.bat shell_test_run"\r\n',
    'start "玩偶触摸测试（按产品档）看这个窗口" cmd /c "%HERE%ESP-Spot测试菜单.bat shell_test_run"\r\n',
    'E2 item15 window title')

# ===================================================================
# E3  第 16 项界面：显示产品档（期望映射 / 角色 / 语言）
# ===================================================================
sub(
    'call :level_load\r\n'
    'if defined LVTAG (\r\n'
    '    call :level_volume\r\n'
    '    echo   本次档位（第 15 项记录）：!LVTAG!  阈值 !LVTH!  sens level !LVSENS!\r\n'
    '    echo   本次音量（第 15 项记录）：!LVVOL! / 100（第 1 层；pin=!LVVOLPIN!。只记录、不参与 PASS/FAIL）\r\n'
    ') else (\r\n'
    '    call :level_row v1b\r\n'
    '    call :level_volume\r\n'
    '    echo   本次档位：第 15 项还没记录（没有 _tmp\\touch-level.txt）—— 验收脚本按默认 v1b 判定。\r\n'
    '    echo             默认 v1b 的音量：!LVVOL! / 100（第 1 层）\r\n'
    ')\r\n',
    'call :level_load\r\n'
    'if defined LVTAG (\r\n'
    '    call :level_volume\r\n'
    '    echo   本次档位（第 15 项记录）：!LVTAG!  阈值 !LVTH!  sens level !LVSENS!\r\n'
    '    echo   本次音量（第 15 项记录）：!LVVOL! / 100（第 1 层；pin=!LVVOLPIN!。只记录、不参与 PASS/FAIL）\r\n'
    ') else (\r\n'
    '    call :level_row v1b\r\n'
    '    call :level_volume\r\n'
    '    echo   本次档位：第 15 项还没记录（没有 _tmp\\touch-level.txt）—— 验收脚本按默认 v1b 判定。\r\n'
    '    echo             默认 v1b 的音量：!LVVOL! / 100（第 1 层）\r\n'
    ')\r\n'
    'call :profile_load\r\n'
    'if defined PVTAG (\r\n'
    '    call :profile_map\r\n'
    '    echo   本次产品档（第 15 项记录）：!PVTAG!   角色 !PVROLE! / 语言 !PVLANG!\r\n'
    '    echo   期望映射（验收脚本按它判 A1b/A3）：!PVMAP!\r\n'
    ') else (\r\n'
    '    echo   本次产品档：第 15 项还没记录（没有 _tmp\\touch-profile.txt）—— 验收脚本按 santa 产品档判。\r\n'
    ')\r\n',
    'E3 item16 banner')

sub(
    "echo     1 说「圣诞老人」          2 IO13 肚子点 摸两下\r\n"
    "echo     3 IO14 脖子点 摸两下      4 IO3 鼻子点 短按 + 长按\r\n"
    "echo     5 IO9 帽子点 摸一下       6 IO7 音乐点 摸一下\r\n"
    "echo     7 摇一摇                  8 唤醒后说「讲个圣诞故事」\r\n",
    "echo     （具体的四个触点按**上面的产品档**来 —— 不同产品答的台词不一样，\r\n"
    "echo       santa 档 = IO13 肚子 / IO14 脖子 / IO3 鼻子 / IO9 帽子）\r\n"
    "echo     1 说唤醒词（santa 档 =「圣诞老人」）   2 IO13 摸两下\r\n"
    "echo     3 IO14 摸两下              4 IO3 短按 + 长按\r\n"
    "echo     5 IO9 摸一下               6 IO7 音乐点 摸一下\r\n"
    "echo     7 摇一摇                   8 唤醒后说一句话（santa 档 =「讲个圣诞故事」）\r\n",
    'E3 item16 action table')

# ===================================================================
# E4  子任务 :run_shell_test —— 照产品档烧固件/资源包/绑定
# ===================================================================
sub(
    'echo ============================================================\r\n'
    'echo   玩偶触摸测试：santa·zh + 测试映射固件\r\n'
    'echo ============================================================\r\n'
    'echo.\r\n'
    'echo   串口：!AITOY_PDESC!\r\n'
    'echo   档位：!LVTAG!（第 !LVSEL! 号）  阈值 !LVTH!  sens level !LVSENS!  产物 !LVDIR!\\\r\n'
    'echo   播放音量：!LVVOL! / 100（第 1 层；pin=!LVVOLPIN!）\r\n'
    'echo   档位记录：C:\\AITOY\\_tmp\\touch-level.txt（第 16 项按它验收）\r\n'
    'echo.\r\n'
    'echo ------------------------------------------------------------\r\n'
    'echo   [1/4] 编译并烧测试固件 !LVDIR!\\xiaozhi.bin\r\n'
    'echo ------------------------------------------------------------\r\n',
    'call :profile_load\r\n'
    'if not defined PVTAG (\r\n'
    '    echo   [提示] 没有 _tmp\\touch-profile.txt（第 15 项没选产品档？）—— 按默认 santa 处理。\r\n'
    '    call :profile_row santa\r\n'
    ')\r\n'
    'call :profile_map\r\n'
    'echo ============================================================\r\n'
    'echo   玩偶触摸测试：按产品档烧 固件 + 资源包 + 云端绑定\r\n'
    'echo ============================================================\r\n'
    'echo.\r\n'
    'echo   串口：!AITOY_PDESC!\r\n'
    'echo   产品档：!PVTAG!   角色 !PVROLE! / 语言 !PVLANG!   档位 !PVLEVEL!\r\n'
    'echo   期望映射：!PVMAP!\r\n'
    'echo   档位：!LVTAG!（第 !LVSEL! 号）  阈值 !LVTH!  sens level !LVSENS!  产物 !LVDIR!\\\r\n'
    'echo   播放音量：!LVVOL! / 100（第 1 层；pin=!LVVOLPIN!）\r\n'
    'echo   记录：C:\\AITOY\\_tmp\\touch-profile.txt（产品档）+ _tmp\\touch-level.txt（档位）\r\n'
    'echo         —— 第 16 项按这两份验收\r\n'
    'echo.\r\n'
    'echo ------------------------------------------------------------\r\n'
    'echo   [1/4] 编译并烧产品档固件 build-!PVTAG!\\xiaozhi.bin\r\n'
    'echo         build-test-profile.bat !PVTAG! flash !AITOY_PORT!\r\n'
    'echo ------------------------------------------------------------\r\n',
    'E4 run_shell_test head')

sub(
    'call "%HERE%build-test-sens.bat" !LVTAG! flash !AITOY_PORT!\r\n'
    'if errorlevel 1 goto :shell_test_fail\r\n'
    'echo.\r\n'
    'echo ------------------------------------------------------------\r\n'
    'echo   [2/4] 烧资源包 santa-zh    [3/4] 云端绑定 ag_santa_zh\r\n'
    'echo ------------------------------------------------------------\r\n'
    'call "%HERE%flash-assets.bat" santa zh !AITOY_PORT!\r\n'
    'if errorlevel 1 goto :shell_test_fail\r\n',
    'call "%HERE%build-test-profile.bat" !PVTAG! flash !AITOY_PORT!\r\n'
    'if errorlevel 1 goto :shell_test_fail\r\n'
    'echo.\r\n'
    'echo ------------------------------------------------------------\r\n'
    'echo   [2/4] 烧资源包 !PVROLE!-!PVLANG!    [3/4] 云端绑定 ag_!PVROLE!_!PVLANG!\r\n'
    'echo ------------------------------------------------------------\r\n'
    'call "%HERE%flash-assets.bat" !PVROLE! !PVLANG! !AITOY_PORT!\r\n'
    'if errorlevel 1 goto :shell_test_fail\r\n',
    'E4 run_shell_test flash')

sub(
    'for /f "usebackq tokens=1,* delims==" %%a in (`powershell -NoProfile -ExecutionPolicy Bypass -File "%HERE%tools\\doll-identity.ps1" -DollRole santa -DollLang zh`) do (\r\n'
    '    if /i "%%a"=="CARD" set "CARD=%%b"\r\n'
    ')\r\n'
    'if defined CARD echo   [OK] 身份卡：!CARD!\r\n'
    'if not defined CARD echo   [提示] 读不到身份卡 —— 手工跑 tools\\doll-identity.ps1 -DollRole santa -DollLang zh 看原因\r\n',
    'for /f "usebackq tokens=1,* delims==" %%a in (`powershell -NoProfile -ExecutionPolicy Bypass -File "%HERE%tools\\doll-identity.ps1" -DollRole !PVROLE! -DollLang !PVLANG!`) do (\r\n'
    '    if /i "%%a"=="CARD" set "CARD=%%b"\r\n'
    ')\r\n'
    'if defined CARD echo   [OK] 身份卡：!CARD!\r\n'
    'if not defined CARD echo   [提示] 读不到身份卡 —— 手工跑 tools\\doll-identity.ps1 -DollRole !PVROLE! -DollLang !PVLANG! 看原因\r\n',
    'E4 run_shell_test identity')

sub(
    'echo   测试映射：hand=IO13 肚子点 ｜ foot=IO14 脖子点 ｜ nose=IO3 鼻子点^(短按/长按^) ｜ hat=IO9 帽子点 ｜ bgm=IO7 音乐点\r\n'
    'echo   期望开机日志：TOUCH TEST MAPPING ^(belly pad IO13 -^> hand_1/hand_2, neck pad IO14 -^> foot_1/foot_2^)\r\n'
    'echo                 touch sensitivity: threshold=!LVTX! milli=... ^(sens level !LVSENS!^)\r\n',
    'echo   本产品档的四个触点：IO3=!PVIO3! ｜ IO9=!PVIO9! ｜ IO13=!PVIO13! ｜ IO14=!PVIO14! ｜ bgm=IO7 音乐点\r\n'
    'echo   期望开机日志：!PVMAP!\r\n'
    'echo                 touch sensitivity: threshold=!LVTX! milli=... ^(sens level !LVSENS!^)\r\n'
    'echo                 （老测试映射固件那两行 TOUCH TEST MAPPING 只有 santa 档才等价 ——\r\n'
    'echo                  产品档固件打的是上面那行真实映射，第 16 项按产品档判 A1b）\r\n',
    'E4 run_shell_test expected log')

sub(
    'echo   摸点顺序（唤醒词 sheng dan lao ren）：\r\n'
    'echo     IO13 点两下 hand_1/hand_2 - IO14 点两下 foot_1/foot_2 - IO3 点一下 nose_1、长按 nose_long\r\n'
    'echo     IO9 点一下 hat_1 - IO7 点一下音乐（bgm_1..3 随机）\r\n',
    'echo   摸点顺序（唤醒词来自产品档的角色，本档 = !PVROLE! !PVLANG!）：\r\n'
    'echo     IO3=!PVIO3! ｜ IO9=!PVIO9! ｜ IO13=!PVIO13! ｜ IO14=!PVIO14! 各摸一下\r\n'
    'echo     IO7 点一下音乐（bgm_1..3 随机）—— 具体期望哪几条 clip 见第 16 项的验收记录\r\n',
    'E4 run_shell_test touch order')

sub(
    'echo   [OK] 四步都跑完了：固件=!LVDIR!（档位 !LVTAG! 阈值 !LVTH!），资源包=santa-zh，云端=ag_santa_zh\r\n'
    'echo        接下来把板子塞进玩偶里，按上面的顺序摸五个点（音量想核对就看第 16 项记录里的 audio volume 行）；\r\n'
    'echo        串口日志里每摸一下会打一行 touch: hand N / touch: foot N。\r\n',
    'echo   [OK] 四步都跑完了：固件=build-!PVTAG!（档位 !LVTAG! 阈值 !LVTH!），资源包=!PVROLE!-!PVLANG!，云端=ag_!PVROLE!_!PVLANG!\r\n'
    'echo        接下来把板子塞进玩偶里，按上面的顺序摸四个触点（音量想核对就看第 16 项记录里的 audio volume 行）；\r\n'
    'echo        串口日志里每摸一下会打一行 touch: ^<功能名^> N（例：touch: belly 1 / touch: hand 2）。\r\n',
    'E4 run_shell_test tail')

sub(
    'echo          想单独重来某一步：build-test-sens.bat !LVTAG! flash [COMx] 或 flash-assets.bat santa zh [COMx]\r\n',
    'echo          想单独重来某一步：build-test-profile.bat !PVTAG! flash [COMx] 或 flash-assets.bat !PVROLE! !PVLANG! [COMx]\r\n',
    'E4 shell_test_fail hint')

# 子任务标题
sub(
    'title 玩偶触摸测试 santa·zh（第 15 项：选中的档位）\r\n',
    'title 玩偶触摸测试（第 15 项：产品档 + 选中的档位）\r\n',
    'E4 run_shell_test title')

# ===================================================================
# E5  第 16 项子任务：把产品档也打出来
# ===================================================================
sub(
    'if defined AITOY_PORT (\r\n'
    '    echo   串口：!AITOY_PORT! 自动识别\r\n'
    ') else (\r\n'
    '    echo   串口：没识别到 —— 下面的脚本会再认一次；还认不到它会说清怎么办并停下\r\n'
    ')\r\n'
    'call :level_load\r\n'
    'if defined LVTAG (\r\n'
    '    echo   档位：!LVTAG!（第 !LVSEL! 号）  阈值 !LVTH!  sens level !LVSENS!\r\n'
    ') else (\r\n'
    '    echo   档位：没有 _tmp\\touch-level.txt —— 先跑第 15 项选档；脚本会按默认 v1b 判（阈值 0.050）。\r\n'
    ')\r\n',
    'if defined AITOY_PORT (\r\n'
    '    echo   串口：!AITOY_PORT! 自动识别\r\n'
    ') else (\r\n'
    '    echo   串口：没识别到 —— 下面的脚本会再认一次；还认不到它会说清怎么办并停下\r\n'
    ')\r\n'
    'call :level_load\r\n'
    'if defined LVTAG (\r\n'
    '    echo   档位：!LVTAG!（第 !LVSEL! 号）  阈值 !LVTH!  sens level !LVSENS!\r\n'
    ') else (\r\n'
    '    echo   档位：没有 _tmp\\touch-level.txt —— 先跑第 15 项选档；脚本会按默认 v1b 判（阈值 0.050）。\r\n'
    ')\r\n'
    'call :profile_load\r\n'
    'if defined PVTAG (\r\n'
    '    call :profile_map\r\n'
    '    echo   产品档：!PVTAG!   角色 !PVROLE! / 语言 !PVLANG!\r\n'
    '    echo   期望映射：!PVMAP!\r\n'
    ') else (\r\n'
    '    echo   产品档：没有 _tmp\\touch-profile.txt —— 先跑第 15 项选产品档；脚本会按默认 santa 档判。\r\n'
    ')\r\n',
    'E5 run_touch_verify banner')

# ===================================================================
# E6  新子程序：:profile_row / :profile_load / :profile_pick / :profile_map / :pincnt /
#      :level_applyprofile —— 插在 :level_row 的说明块之前
# ===================================================================
PROFILE_BLOCK = r'''REM ==================================================================
REM  产品档约定（2026-09-30）：真源只有一份 C:\AITOY\tools\touch-profiles.txt
REM    第 15 项 -> :profile_pick（打印真源表 + 选产品档 + 写 _tmp\touch-profile.txt）
REM    第 15 项子任务 / 第 16 项读它 -> :profile_load；:profile_row <tag> 按 tag 取一行
REM    保证一致的是 tools\check-profiles.ps1（改产品档后跑它，不一致会响）
REM  本文件不抄产品档表：哪款产品答哪四个功能只住在 touch-profiles.txt 里。
REM ==================================================================
:profile_row
rem  按产品 tag（如 bear_teddy）从真源取一行 -> PV* 变量。
rem  找不到 / 文件不在 -> PV* 全空（调用方自己决定，绝不猜一个默认档）。
set "PVTAG="
set "PVROLE="
set "PVLANG="
set "PVLEVEL="
set "PVIO3="
set "PVIO9="
set "PVIO13="
set "PVIO14="
set "PVIO14X="
if not exist "%HERE%tools\touch-profiles.txt" exit /b 0
for /f "usebackq tokens=1-8 delims=|" %%a in (`findstr /v /b /c:"#" "%HERE%tools\touch-profiles.txt"`) do (
    if not "%%a"=="product_tag" (
        if /i "%%a"=="%~1" (
            set "PVTAG=%%a"
            set "PVROLE=%%b"
            set "PVLANG=%%c"
            set "PVLEVEL=%%d"
            set "PVIO3=%%e"
            set "PVIO9=%%f"
            set "PVIO13=%%g"
            set "PVIO14X=%%h"
        )
    )
)
rem  第 8 列后面还跟着第 9 列备注，cmd 的最后一个 token 会把余下的都吞进来，再按 | 切一刀。
set "PVIO14="
for /f "tokens=1 delims=|" %%z in ("!PVIO14X!") do set "PVIO14=%%z"
set "PVIO14X="
exit /b 0

:profile_load
rem  读 C:\AITOY\_tmp\touch-profile.txt（第 15 项写的本次产品档）-> PV* 变量
rem  文件不在 / 读不到 -> PV* 全空（调用方自己决定；那条路会退回默认 santa 档）
set "PVTAG="
set "PVROLE="
set "PVLANG="
set "PVLEVEL="
set "PVIO3="
set "PVIO9="
set "PVIO13="
set "PVIO14="
set "PVMAP="
if not exist "C:\AITOY\_tmp\touch-profile.txt" exit /b 0
for /f "usebackq tokens=1,* delims==" %%a in ("C:\AITOY\_tmp\touch-profile.txt") do (
    if /i "%%a"=="product_tag" set "PVTAG=%%b"
    if /i "%%a"=="role" set "PVROLE=%%b"
    if /i "%%a"=="lang" set "PVLANG=%%b"
    if /i "%%a"=="level_tag" set "PVLEVEL=%%b"
    if /i "%%a"=="io3" set "PVIO3=%%b"
    if /i "%%a"=="io9" set "PVIO9=%%b"
    if /i "%%a"=="io13" set "PVIO13=%%b"
    if /i "%%a"=="io14" set "PVIO14=%%b"
    if /i "%%a"=="map" set "PVMAP=%%b"
)
exit /b 0

:pincnt
rem  功能名 -> 轮播条数（与 main\Kconfig.projbuild + config.h 的 DOLL_PAD_FN_CNT_* 一一对应；
rem  nose 的 2 = 短按 nose_1.ogg + 长按 nose_long.ogg）。出参 = %2。
set "PC=0"
if /i "%~1"=="hand" set "PC=2"
if /i "%~1"=="foot" set "PC=2"
if /i "%~1"=="belly" set "PC=4"
if /i "%~1"=="head" set "PC=2"
if /i "%~1"=="nose" set "PC=2"
if /i "%~1"=="hat" set "PC=1"
if /i "%~1"=="neck" set "PC=1"
if /i "%~1"=="off" set "PC=0"
set "%~2=%PC%"
exit /b 0

:profile_map
rem  按 PV* 拼出**期望映射**那一行（与 build-test-profile.bat / config.h 同一句格式）-> PVMAP
set "PVMAP="
if not defined PVTAG exit /b 0
call :pincnt "!PVIO3!" PC3
call :pincnt "!PVIO9!" PC9
call :pincnt "!PVIO13!" PC13
call :pincnt "!PVIO14!" PC14
set "PVMAP=touch pads ready (profile): IO3=!PVIO3!(!PC3!) IO9=!PVIO9!(!PC9!) IO13=!PVIO13!(!PC13!) IO14=!PVIO14!(!PC14!)"
exit /b 0

:profile_pick
rem  第 15 项的选产品档：打印真源表 -> set /p -> 落盘 _tmp\touch-profile.txt。
rem  回车 = santa（定稿档：四个触点与现网 build-test-v1b 完全一致）；认不得的 tag -> 提示后按 santa。
rem  选完顺便把该产品档的档位（level_tag）在档位表里查一次，供 :level_pick / :level_applyprofile 用。
set "PVFILE=C:\AITOY\_tmp\touch-profile.txt"
if not exist "%HERE%tools\touch-profiles.txt" (
    echo   [失败] 产品档真源不在：%HERE%tools\touch-profiles.txt —— 修好它再跑第 15 项。
    exit /b 1
)
echo ------------------------------------------------------------
echo   选产品档（回车 = santa 圣诞老人·定稿档；表 = tools\touch-profiles.txt 唯一真源）
echo ------------------------------------------------------------
for /f "usebackq tokens=1-8 delims=|" %%a in (`findstr /v /b /c:"#" "%HERE%tools\touch-profiles.txt"`) do (
    if not "%%a"=="product_tag" echo     %%a   角色 %%b / 语言 %%c / 档位 %%d / IO3=%%e IO9=%%f IO13=%%g
)
set "PVTAGIN="
set /p PVTAGIN=请输入产品档名后回车（直接回车=santa 定稿档）: 
if not defined PVTAGIN set "PVTAGIN=santa"
call :profile_row "!PVTAGIN!"
if not defined PVTAG (
    echo   [提示] "!PVTAGIN!" 不在产品档表里 —— 按默认 santa 处理。
    call :profile_row santa
)
if not defined PVTAG (
    echo   [失败] 产品档表读不到 / 默认 santa 也取不到 —— 修好 tools\touch-profiles.txt 再跑第 15 项。
    exit /b 1
)
call :level_row "!PVLEVEL!"
if not defined LVTAG (
    echo   [失败] 产品档 !PVTAG! 引用的档位 "!PVLEVEL!" 在 tools\touch-levels.txt 里找不到 —— 先修产品档那一行。
    exit /b 1
)
set "PVDEFSEL=!LVSEL!"
call :profile_map
echo   本次产品档：!PVTAG!   角色 !PVROLE! / 语言 !PVLANG!   档位 !PVLEVEL!
echo   四个触点（功能名，真的答哪几条 clip 由开机日志定）：IO3=!PVIO3!  IO9=!PVIO9!  IO13=!PVIO13!  IO14=!PVIO14!
echo   期望映射：!PVMAP!
if not exist "C:\AITOY\_tmp\" mkdir "C:\AITOY\_tmp" >nul 2>nul
> "!PVFILE!" echo # written by ESP-Spot test menu item 15 - the product profile in use. ASCII only.
>>"!PVFILE!" echo product_tag=!PVTAG!
>>"!PVFILE!" echo role=!PVROLE!
>>"!PVFILE!" echo lang=!PVLANG!
>>"!PVFILE!" echo level_tag=!PVLEVEL!
>>"!PVFILE!" echo io3=!PVIO3!
>>"!PVFILE!" echo io9=!PVIO9!
>>"!PVFILE!" echo io13=!PVIO13!
>>"!PVFILE!" echo io14=!PVIO14!
>>"!PVFILE!" echo map=!PVMAP!
for /f "usebackq tokens=*" %%t in (`powershell -NoProfile -Command "Get-Date -Format 'yyyy-MM-dd HH:mm:ss'"`) do >>"!PVFILE!" echo when=%%t
echo   产品档已记录：!PVFILE!（第 16 项按它读**期望映射**与角色/语言）
exit /b 0

:level_applyprofile
rem  产品档的档位 > 刚选的档位：第 15 项烧的是**产品档固件**，档位住在产品档那一行里。
rem  例外：产品档的四个触点正好是 nose/hat/hand/foot（= santa 定稿档）时，老测试映射固件
rem  （build-test-sens.bat <档>）的那套映射与它**逐字相同**，所以那条老路照旧可用（档位 A/B 不丢）。
if not defined PVLEVEL exit /b 0
if /i "!LVTAG!"=="!PVLEVEL!" exit /b 0
if /i "!PVTAG!"=="santa" exit /b 0
echo   [提示] 产品档 !PVTAG! 的档位真源是 !PVLEVEL!（见 tools\touch-profiles.txt），刚选的是 !LVTAG!。
echo          本项按**产品档**的 !PVLEVEL! 编（要换档位就改产品档那一行，改完跑 tools\check-profiles.ps1）。
call :level_row "!PVLEVEL!"
if not defined LVTAG (
    echo   [失败] 产品档 !PVTAG! 引用的档位 "!PVLEVEL!" 在 tools\touch-levels.txt 里找不到 —— 先修那一行。
    exit /b 1
)
exit /b 0

:profile_allows_custom
rem  4 号"自定义阈值"走的是 build-test-sens.bat（= 老**测试映射**固件：IO3=nose IO9=hat
rem  IO13=hand IO14=foot）。只有产品档的四个触点与它逐字相同时，这个选项才验得对。
if not defined PVTAG exit /b 0
if /i "!PVIO3!"=="nose" if /i "!PVIO9!"=="hat" if /i "!PVIO13!"=="hand" if /i "!PVIO14!"=="foot" exit /b 0
exit /b 1

'''
sub(
    'REM ==================================================================\r\n'
    'REM  档位约定（2026-09-29）：真源只有一份 C:\\AITOY\\tools\\touch-levels.txt\r\n',
    PROFILE_BLOCK.replace('\n', '\r\n') +
    'REM ==================================================================\r\n'
    'REM  档位约定（2026-09-29）：真源只有一份 C:\\AITOY\\tools\\touch-levels.txt\r\n',
    'E6 profile block')

# ===================================================================
# E7  :level_pick —— 在产品档之后把档位对齐（并让默认档 = 产品档的档位）
# ===================================================================
sub(
    'if defined LVTAG (\r\n'  # 不唯一，改用更长锚点
    , None, 'noop') if False else None

sub(
    'if "!LVSEL!"=="4" goto :level_custom\r\n'
    'call :level_row !LVSEL!\r\n',
    'if "!LVSEL!"=="4" (\r\n'
    '    call :profile_allows_custom\r\n'
    '    if errorlevel 1 (\r\n'
    '        echo   [提示] 4 号「自定义阈值」走的是 build-test-sens.bat＝老**测试映射**固件\r\n'
    '        echo          ^(IO3=nose IO9=hat IO13=hand IO14=foot^)，与产品档 !PVTAG!\r\n'
    '        echo          ^(IO3=!PVIO3! IO9=!PVIO9! IO13=!PVIO13! IO14=!PVIO14!^) 不是同一套映射 ——\r\n'
    '        echo          拿它去验这个产品档会验错，所以本次不填自定义阈值，按产品档的档位 !PVLEVEL! 编。\r\n'
    '        echo          要给这个产品档换阈值：改它那一行的档位 tag（或改那档的 sdkconfig）。\r\n'
    '        set "LVSEL=!PVDEFSEL!"\r\n'
    '        call :level_row "!PVDEFSEL!"\r\n'
    '    )\r\n'
    ')\r\n'
    'if "!LVSEL!"=="4" goto :level_custom\r\n'
    'call :level_row !LVSEL!\r\n',
    'E7 custom guard')

sub(
    'call :level_row !LVSEL!\r\n'
    'if not defined LVTAG (\r\n'
    '    echo   [提示] "!LVSEL!" 不在档位表里 —— 按默认 7 = v1b 定稿档处理。\r\n'
    '    set "LVSEL=7"\r\n'
    '    call :level_row 7\r\n'
    ')\r\n'
    'if not defined LVTAG (\r\n'
    '    echo   [失败] 档位表 tools\\touch-levels.txt 读不到 / 默认档也取不到 —— 修好它再跑第 15 项。\r\n'
    '    exit /b 1\r\n'
    ')\r\n'
    'call :level_volume\r\n',
    'call :level_row !LVSEL!\r\n'
    'if not defined LVTAG (\r\n'
    '    echo   [提示] "!LVSEL!" 不在档位表里 —— 按默认 7 = v1b 定稿档处理。\r\n'
    '    set "LVSEL=7"\r\n'
    '    call :level_row 7\r\n'
    ')\r\n'
    'if not defined LVTAG (\r\n'
    '    echo   [失败] 档位表 tools\\touch-levels.txt 读不到 / 默认档也取不到 —— 修好它再跑第 15 项。\r\n'
    '    exit /b 1\r\n'
    ')\r\n'
    'rem  产品档优先：本项烧的是产品档固件，它的档位在产品档那一行里（santa 档例外，见子程序）。\r\n'
    'call :level_applyprofile\r\n'
    'if errorlevel 1 exit /b 1\r\n'
    'call :level_volume\r\n',
    'E7 applyprofile call')

# 档位文件多记一条"烧录器"——产品档走 build-test-profile.bat
sub(
    '>>"!LVFILE!" echo burner=build-test-sens.bat !LVTAG!\r\n',
    '>>"!LVFILE!" echo burner=build-test-sens.bat !LVTAG!\r\n'
    '>>"!LVFILE!" echo product_tag=!PVTAG!\r\n',
    'E7 level file product_tag')

open(p, 'wb').write(t.encode('gbk'))
print('menu edits done; CRLF =', t.count('\r\n'), 'LF-only =', t.count('\n') - t.count('\r\n'))
