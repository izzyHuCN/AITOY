# -*- coding: utf-8 -*-
# 2026-10-03 菜单：santa 档文案 nose->belly（santa_r05 立式摆件）+ :839 特判改四触点判定
# + 期望开机日志加灯环后缀提示。stdout = 打过补丁的 GBK 字节；脚本自己不写文件。
import sys

with open(r"C:\AITOY\ESP-Spot测试菜单.bat", "r", encoding="gbk", newline="") as f:
    txt = f.read()

def rep(old, new, label, expect=1):
    global txt
    o = old.replace("\n", "\r\n")
    n = new.replace("\n", "\r\n")
    c = txt.count(o)
    if c != expect:
        sys.exit("FAIL[%s]: found %d, expected %d" % (label, c, expect))
    txt = txt.replace(o, n)
    print("OK[%s]" % label, file=sys.stderr)

# 1) 0a 说明：回车 = santa 那一行
rep("echo         回车 = santa（圣诞老人·中文，四个触点 = nose/hat/hand/foot，= 现网定稿档）。",
    "echo         回车 = santa（圣诞老人·立式摆件，四个触点 = belly/hat/hand/foot，另加灯环 12 颗 @IO45）。",
    "menu-0a")

# 2) santa 的 clip 说明（IO13 手 / IO14 脚 / IO3 肚子 / IO9 帽子）
rep("""echo        触点答哪几条 clip 由产品档那一行说了算；santa 档 = IO13 肚子点 hand_1/2、
echo        IO14 脖子点 foot_1/2、IO3 鼻子点 ^(短按 nose_1 / 长按 nose_long^)、IO9 帽子点 hat_1""",
"""echo        触点答哪几条 clip 由产品档那一行说了算；santa 档 = IO13 手点 hand_1/2、
echo        IO14 脚点 foot_1/2、IO3 肚子点 belly_1..4、IO9 帽子点 hat_1（+ 灯环 12 颗 @IO45）""",
    "menu-clips")

# 3) 第 16 项说明：老那两行不再由 santa 认
rep("echo        并要求见到**产品档那一行**（touch pads ready ^(profile^): IO3=... ...）；santa 档另认老测试映射那两行",
    "echo        并要求见到**产品档那一行**（touch pads ready ^(profile^): IO3=... ...）；四触点正好=老映射(nose/hat/hand/foot)的档才另认那两行",
    "menu-a1b-note")

# 4) 没记录产品档时的动作表说明
rep("""echo       santa 档 = IO13 肚子 hand / IO14 脖子 foot / IO3 鼻子 nose / IO9 帽子 hat）""",
    """echo       santa 档 = IO13 手 hand / IO14 脚 foot / IO3 肚子 belly / IO9 帽子 hat）""",
    "menu-actions")

# 5) :level_applyprofile —— santa 特判（按标签放行）改成四触点判定（只认老测试映射那一套）
rep("""rem  例外：产品档的四个触点正好是 nose/hat/hand/foot（= santa 定稿档）时，老测试映射固件
rem  （build-test-sens.bat <档>）的那套映射与它**逐字相同**，所以那条老路照旧可用（档位 A/B 不丢）。
if not defined PVLEVEL exit /b 0
if /i "!LVTAG!"=="!PVLEVEL!" exit /b 0
if /i "!PVTAG!"=="santa" exit /b 0""",
"""rem  例外：产品档的四个触点正好是 nose/hat/hand/foot（= 老**测试映射**）时，老测试映射固件
rem  （build-test-sens.bat <档>）的那套映射与它**逐字相同**，所以那条老路照旧可用（档位 A/B 不丢）。
rem  2026-10-03：判定从"标签 == santa"改成**按四触点**（santa 档改 belly 后不再等于老映射，
rem  按标签放行会错放 —— 与下面 :profile_allows_custom 同一套写法）。
if not defined PVLEVEL exit /b 0
if /i "!LVTAG!"=="!PVLEVEL!" exit /b 0
if /i "!PVIO3!"=="nose" if /i "!PVIO9!"=="hat" if /i "!PVIO13!"=="hand" if /i "!PVIO14!"=="foot" exit /b 0""",
    "menu-gate839")

# 6) 身份卡：老映射两行的等价条件改成四触点口径
rep("echo                 （老测试映射固件那两行 TOUCH TEST MAPPING 只有 santa 档才等价 ——",
    "echo                 （老测试映射固件那两行 TOUCH TEST MAPPING 只有四触点=老映射的档才等价 ——",
    "menu-1273")

# 7) 期望开机日志下面加灯环后缀提示（第 12 列 led 非空的档）
rep("""echo                 touch sensitivity: threshold=!LVTX! milli=... ^(sens level !LVSENS!^)""",
"""echo                 touch sensitivity: threshold=!LVTX! milli=... ^(sens level !LVSENS!^)
echo                 （第 12 列 led 非空的档，映射行末尾还有 ", led=IO45 x12" 后缀 —— 第 16 项 A1e 按它判）""",
    "menu-led-hint")

sys.stdout.buffer.write(txt.encode("gbk"))
print("OK: 7 replacements", file=sys.stderr)
