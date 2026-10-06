# -*- coding: utf-8 -*-
# 把 tools\touch-profiles.txt 里某一行的第 10 列（bgm）设成 on/off。
# 用法: python _tmp\_set_bgm.py cookie_r25 on
# 只在临时做兼容性对比时用；正常改表请手工改（表里写着规矩）。
import sys

tag, val = sys.argv[1], sys.argv[2].lower()
assert val in ("on", "off")
P = r"C:\AITOY\tools\touch-profiles.txt"
raw = open(P, "rb").read()
t = raw.decode("utf-8").replace("\r\n", "\n")
out, hit = [], 0
for ln in t.split("\n"):
    f = ln.split("|")
    if len(f) >= 9 and f[0] == tag:
        hit += 1
        if len(f) == 10:
            f[9] = val
        elif len(f) == 9:
            f.append(val)
        else:
            raise SystemExit("row %s has %d fields" % (tag, len(f)))
        ln = "|".join(f)
    out.append(ln)
assert hit == 1, "matched %d rows for tag %s" % (hit, tag)
open(P, "wb").write("\n".join(out).replace("\n", "\r\n").encode("utf-8"))
print("set %s bgm=%s" % (tag, val))
for ln in open(P, "rb").read().decode("utf-8").split("\r\n"):
    if ln.startswith(tag + "|"):
        print("  row:", ln)
