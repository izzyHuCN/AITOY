# -*- coding: utf-8 -*-
"""只读：按 **文件大小口径**（= 资源管理器"大小"列，sum of st_size）量 C:\\AITOY。
   python measure_apparent.py [深度]    深度默认 2；另打印 _tmp / esp-spot / doll-voice 的深度 2 明细。
"""
import os
import sys
from pathlib import Path

A = Path(r"C:\AITOY")


def app_size(p: Path) -> tuple:
    """(文件大小合计, 文件数)"""
    t = n = 0
    for root, _d, files in os.walk(p):
        for f in files:
            try:
                t += os.path.getsize(os.path.join(root, f))
                n += 1
            except OSError:
                pass
    return t, n


def show(title, items, limit=40):
    print(f"\n===== {title} =====")
    rows = sorted(((app_size(p), p) for p in items), reverse=True, key=lambda x: x[0][0])
    tot = sum(r[0][0] for r in rows)
    for (s, n), p in rows[:limit]:
        print(f"  {s / 1024 / 1024:>9.1f} MB  {n:>6} 文件  {p.name}")
    print(f"  ---- 合计 {tot / 1024 / 1024 / 1024:.2f} GB / {sum(r[0][1] for r in rows)} 文件")


top = [p for p in A.iterdir() if p.is_dir()]
show("C:\\AITOY 一级（文件大小口径）", top)

tmp = A / "_tmp"
if tmp.is_dir():
    show("_tmp 明细（含 flutter_setup！）", [p for p in tmp.iterdir() if p.is_dir()])

xz = A / "esp-spot" / "example" / "xiaozhi_wakeword_up"
if xz.is_dir():
    show("固件工程一级（build* 是构建产物）", [p for p in xz.iterdir() if p.is_dir()])

dv = A / "doll-voice"
if dv.is_dir():
    small = [p for p in dv.iterdir() if p.is_dir() and (app_size(p)[0] < 3 * 1024 * 1024)]
    show("doll-voice 里的小目录（角色音源之外的中间物）", small, limit=25)

total, files = app_size(A)
print(f"\n>>> C:\\AITOY 全部：{total / 1024 / 1024 / 1024:.2f} GB（文件大小口径）/ {files} 个文件")
