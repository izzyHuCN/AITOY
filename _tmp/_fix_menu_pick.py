# -*- coding: utf-8 -*-
"""菜单第 15 项选档：两处小加固
   ① 空输入（直接回车）也算默认档 —— 原来只判 `if not defined`，空串会走"不在表里"的提示
   ② 自定义档校验不过、回到选档前把 LVSEL 清掉 —— 否则输入被 EOF/空行复用会原地打转"""
import io

P = r"C:\AITOY\ESP-Spot测试菜单.bat"
CR = "\r\n"
t = io.open(P, "r", encoding="gbk", newline="").read()
o = t
def rep(a, b):
    global t
    a, b = a.replace("\n", CR), b.replace("\n", CR)
    assert t.count(a) == 1, "anchor x%d: %r" % (t.count(a), a[:60])
    t = t.replace(a, b)

rep("""if not defined LVSEL set "LVSEL=1"
if "!LVSEL!"=="4" goto :level_custom
""",
"""if not defined LVSEL set "LVSEL=1"
if "!LVSEL!"=="" set "LVSEL=1"
if "!LVSEL!"=="4" goto :level_custom
""")

rep("""    echo          下限 0.005 很灵、容易误触发；上限 0.060 = 生产基线。
    echo.
    goto :level_pick
""",
"""    echo          下限 0.005 很灵、容易误触发；上限 0.060 = 生产基线。
    echo.
    set "LVSEL="
    goto :level_pick
""")

assert t != o
io.open(P, "w", encoding="gbk", newline="").write(t)
b = io.open(P, "rb").read()
print("[ok] 菜单两处加固；gbk ok:", bool(b.decode("gbk")), "crlf", b.count(b"\r\n"), "lf", b.count(b"\n"))
