# -*- coding: utf-8 -*-
"""Fix two escaping bugs in the :align_nomac hint of flash-assets.bat.

Bug 1: `->` was left unescaped on two echo lines -> cmd treated it as a redirect and
       swallowed the line, creating junk files in CWD.
Bug 2: `^<...^>` inside a DOUBLE-QUOTED string keeps the carets literally (inside quotes
       `^` is not an escape and `<`/`>` are not redirects), so the carets must go.
"""
P = r"C:\AITOY\flash-assets.bat"
d = open(P, "rb").read().decode("gbk")
assert d.count("\r\n") == d.count("\n")
d = d.replace("\r\n", "\n")

def rep(old, new, cnt=1, tag=""):
    global d
    assert d.count(old) == cnt, "[%s] got %d hits for %r" % (tag, d.count(old), old[:100])
    d = d.replace(old, new, cnt)

# Bug 1: escape the two arrows (they are OUTSIDE quotes -> real redirections if bare)
rep("echo            1) 板子刚写完正在重启，USB 口还没重新枚举出来 -> 等两秒重跑本脚本；",
    "echo            1) 板子刚写完正在重启，USB 口还没重新枚举出来 -^> 等两秒重跑本脚本；",
    tag="line1")
rep("echo            2) 板子在深睡 / USB 线是纯充电线 -> 敲一下板子或按 KEY，再跑菜单第 13 项 -^> 1 体检；",
    "echo            2) 板子在深睡 / USB 线是纯充电线 -^> 敲一下板子或按 KEY，再跑菜单第 13 项 -^> 1 体检；",
    tag="line2")

# Bug 2: inside the double-quoted SQL the carets are literal -> drop them
rep("""-e "UPDATE ai_device SET agent_id='%AGENT%' WHERE mac_address='^<板子MAC^>'\"""",
    """-e "UPDATE ai_device SET agent_id='%AGENT%' WHERE mac_address='<板子MAC>'\"""",
    tag="sqlquotes")

open(P, "wb").write(d.replace("\n", "\r\n").encode("gbk"))
print("OK fixed")

# ---- static guard: no bare < or > in echo lines outside double quotes ----------
import re
L = d.split("\n")
bad = []
for i, l in enumerate(L, 1):
    s = l.strip()
    if not s.lower().startswith("echo"):
        continue
    body = s[4:].lstrip()
    # strip double-quoted segments, then look for bare redirect chars
    outside = re.sub(r'"[^"]*"', "", body)
    if re.search(r'(?<!\^)[<>]', outside):
        bad.append((i, l))
print("echo lines with bare < > outside quotes:", len(bad))
for i, l in bad:
    print("   %d: %s" % (i, l))
