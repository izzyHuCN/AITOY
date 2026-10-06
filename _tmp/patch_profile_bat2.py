# -*- coding: utf-8 -*-
# 修上一步的笔误：tokens=1,3 只取第 1、3 列；应为 tokens=1-3（第 1、2、3 列）。
# 同样 print 到 stdout（GBK），不自己写文件。
import sys

with open(r"C:\AITOY\build-test-profile.bat", "r", encoding="gbk", newline="") as f:
    txt = f.read()

old = 'for /f "usebackq tokens=1,3 delims=|" %%b in ('
new = 'for /f "usebackq tokens=1-3 delims=|" %%b in ('
c = txt.count(old)
if c != 1:
    sys.exit("FAIL: found %d, expected 1" % c)
txt = txt.replace(old, new)
sys.stdout.buffer.write(txt.encode("gbk"))
print("OK: tokens fixed", file=sys.stderr)
