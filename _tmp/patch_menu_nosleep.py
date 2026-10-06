# -*- coding: utf-8 -*-
# 2026-10-04 菜单：深睡 2 分钟 -> 不自动睡（sleep=off，配物理开关）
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

rep("echo         回车 = santa（圣诞老人·立式摆件，四个触点 = belly/hat/hand/foot，另加灯环 12 颗 @IO45、深睡 2 分钟）。",
    "echo         回车 = santa（圣诞老人·立式摆件，四个触点 = belly/hat/hand/foot，另加灯环 12 颗 @IO45）；不自动睡（开机后一直待命，省电用电池上的物理开关断电）。",
    "menu-0a")

rep("""echo   注意：若本档开了深睡（第 13 列 sleep，如 120 秒）—— 静置到点板子会睡（串口静默、
echo         灯灭），摇一摇/敲一下/按 KEY 叫醒（唤醒词在深睡中叫不醒）后再继续验收。""",
"""echo   注意：本批产品档第 13 列 sleep=off（**不自动睡**，开机后一直待命）—— 不会自己睡。
echo         若将来某档写了秒数（如 120）：静置到点会睡（串口静默、灯灭），摇/敲/按 KEY 叫醒
echo         （唤醒词在深睡中叫不醒）后再继续验收。""",
    "menu-sleep-note")

sys.stdout.buffer.write(txt.encode("gbk"))
print("OK: 2 replacements", file=sys.stderr)
