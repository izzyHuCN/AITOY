# -*- coding: utf-8 -*-
# 2026-10-03（二）菜单：第 13 列 sleep 说明 + 摇一摇唤醒/深睡相关文案
# stdout = 打过补丁的 GBK 字节；脚本自己不写文件。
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

# 1) 0a 说明：santa 回车那行加"深睡 2 分钟"
rep("echo         回车 = santa（圣诞老人·立式摆件，四个触点 = belly/hat/hand/foot，另加灯环 12 颗 @IO45）。",
    "echo         回车 = santa（圣诞老人·立式摆件，四个触点 = belly/hat/hand/foot，另加灯环 12 颗 @IO45、深睡 2 分钟）。",
    "menu-0a")

# 2) 期望开机日志下的提示：补一条第 13 列 sleep
rep("echo                 （第 12 列 led 非空的档，映射行末尾还有 \", led=IO45 x12\" 后缀 —— 第 16 项 A1e 按它判）",
    """echo                 （第 12 列 led 非空的档，映射行末尾还有 ", led=IO45 x12" 后缀 —— 第 16 项 A1e 按它判）
echo                 （第 13 列 sleep 非空的档另有 "Deep sleep timer enabled, timeout=120s" —— 第 16 项 A1f 按它判）""",
    "menu-a1f-hint")

# 3) 动作表：摇一摇现在会唤醒
rep("echo     7 摇一摇                         8 唤醒后说一句话（角色 !PVROLE!）",
    """echo     7 摇一摇（现在会唤醒：IMU push/shake -^> 上行）   8 唤醒后说一句话（角色 !PVROLE!）""",
    "menu-shake")

# 4) 动作表后加一条深睡提醒（放在 else 分支之后、"[说明]"之前）
rep("""echo   [说明] 本项只读：不烧录、不改绑定、不碰固件与素材。""",
"""echo   注意：若本档开了深睡（第 13 列 sleep，如 120 秒）—— 静置到点板子会睡（串口静默、
echo         灯灭），摇一摇/敲一下/按 KEY 叫醒（唤醒词在深睡中叫不醒）后再继续验收。
echo   [说明] 本项只读：不烧录、不改绑定、不碰固件与素材。""",
    "menu-sleep-note")

sys.stdout.buffer.write(txt.encode("gbk"))
print("OK: 4 replacements", file=sys.stderr)
