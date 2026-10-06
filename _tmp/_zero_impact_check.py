# -*- coding: utf-8 -*-
"""零影响对比：把当前 bins / sdkconfig / 关键脚本的 size+mtime+md5 与开工前的快照比。"""
import hashlib, io, json, os, time

snap = json.load(io.open(r"C:\AITOY\_tmp\_snap_v1_before.json", encoding="utf-8"))
XZ = r"C:\AITOY\esp-spot\example\xiaozhi_wakeword_up"

def stat(p):
    st = os.stat(p)
    return {"size": st.st_size, "mtime": time.strftime("%Y-%m-%d %H:%M:%S", time.localtime(st.st_mtime)),
            "md5": hashlib.md5(open(p, "rb").read()).hexdigest()}

print("=== 1) 已有的 xiaozhi.bin（一个都不该变）===")
bad = 0
for b, old in snap["bins"].items():
    p = os.path.join(XZ, b, "xiaozhi.bin")
    if old is None:
        print("  %-18s 快照里没有（跳过）" % b); continue
    now = stat(p)
    same = (now == old)
    if not same: bad += 1
    print("  %-18s %s  size=%d  mtime=%s  md5=%s" % (b, "未变" if same else "★变了★",
          now["size"], now["mtime"], now["md5"][:12]))
    if not same:
        print("        旧: size=%d mtime=%s md5=%s" % (old["size"], old["mtime"], old["md5"][:12]))

print()
print("=== 2) sdkconfig（生产四份必须未变；-v0/-v2/-v2s 也一个都不该变）===")
for f, old in snap["sdkconfigs"].items():
    p = os.path.join(XZ, f)
    if not os.path.exists(p):
        print("  %-34s ★不在了★" % f); bad += 1; continue
    now = stat(p)
    same = (now == old)
    if not same: bad += 1
    print("  %-34s %s  size=%d mtime=%s md5=%s" % (f, "未变" if same else "★变了★",
          now["size"], now["mtime"], now["md5"][:12]))

print()
print("=== 3) 新出现的文件（本来就该新增的）===")
for f in sorted(os.listdir(XZ)):
    if f.startswith("sdkconfig") and f not in snap["sdkconfigs"]:
        s = stat(os.path.join(XZ, f))
        print("  新增 %-34s size=%d mtime=%s md5=%s" % (f, s["size"], s["mtime"], s["md5"][:12]))

print()
print("=== 4) 这次改过的脚本（本来就该变）===")
for f, old in snap["scripts"].items():
    p = os.path.join(r"C:\AITOY", f.replace("/", os.sep))
    now = stat(p)
    print("  %-30s %s  size %d -> %d" % (f, "未变" if now == old else "已改",
          old["size"], now["size"]))

print()
print("★ 零影响：变了的已有产物数 = %d（必须为 0）" % bad)
