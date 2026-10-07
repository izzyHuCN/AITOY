# -*- coding: utf-8 -*-
"""清理 C:\\AITOY（2026-10-05，用户："文件夹实在太大了，清理一下，把没用的试听文件啥的都删了"）。
   ⚠️ 绝不触碰 C:\\AITOY\\app（用户 2026-10-05 明确："不要动 app 里面的任何内容"）。
   ⚠️ 保留 _tmp\\flutter_setup（app 线 Flutter 工具链，2 GB）与 _tmp\\sieve（筛选台工具）。

   python cleanup_aitoy.py          # 干跑：列清单 + 报大小
   python cleanup_aitoy.py --go     # 落盘删除
"""
import argparse
import os
import shutil
import sys
from pathlib import Path

A = Path(r"C:\AITOY")
XZ = A / "esp-spot" / "example" / "xiaozhi_wakeword_up"

# ---- ① 旧 build 目录（保留 5 款新产品 + console 两档）----
KEEP_BUILDS = {"build-console", "build-console-en", "build-skeleton_r31", "build-skeleton_r32",
               "build-bear_r33", "build-dachshund_r34", "build-broom_r35"}
DEL_BUILDS = ["build", "build-en", "build-santa", "build-bear_teddy", "build-elf",
              "build-cookie_r25", "build-cookie_r25_bgm", "build-rabbit_r26",
              "build-test", "build-test-v0", "build-test-v1", "build-test-v1b", "build-test-v2",
              "build-test-v2s", "build-test-s2", "build-test-s3", "build-test-s4",
              "build-test-custom", "build-test-loud"]

# ---- ② 旧交付 zip / 旧试听包 / 试听 mp3 ----
DEL_FILES = [
    A / "交付素材_方案一_中文音频.zip",
    A / "交付素材_方案一_英文音频.zip",
    A / "交付素材_方案一_西语音频.zip",
]
DEL_DIRS = [
    A / "音频试听_45套_16条_20260928",
]
MP3_DIRS = [A / "音色试听10_新角色9槽_20260928", A / "音色试听11_新角色5款15槽_20261005",
            A / "音色试听12_第8轮补选_20261005", A / "音色试听13_第9轮_r32zh_en_20261005",
            A / "火山探测_20260926", A / "火山探测_20260927",
            A / "音色试听4_火山", A / "音色试听5_火山"]
PACKS = A / "doll-voice" / "packs"

# ---- ③ _tmp 杂物（显式点名，别扫目录）----
#  ⚠️ 保留（可能是交付稿/工具，不删）：render（含「AI智能玩偶_个性化配置方案_20261002.pdf」和产品裁图，
#     全盘只有这一份）、docgen（生成那份 PDF 的 node 工具与 build.js）、epro2（2dai/3dai 二三代资料）、
#     voices.backup-20261005-pre-sku5.json（voices.json 改动前的回滚点）、sieve、flutter_setup。
TMP = A / "_tmp"
DEL_TMP = ["nrfconnect.apk", "_v1b_dryrun_out2.log",
           "_v1b_dryrun_out3.txt", "_v1b_dryrun_out4.log", "docker-24h.log",
           "volc_probe9", "padtest", "home_check2.png", "home_scrolled.png",
           "xingyou_platform", "_old_push_sec.txt", "add_err.txt",
           "add_sku5_voices.py", "patch_menu_prep_hint.py", "f0.py", "test_prep_profile.ps1",
           "voices_new.json",
           "broom_r35_zh_ogg_backup", "broom_r35_zh_ogg_take2"]

# ---- ④ 根目录垃圾（裸 > 误建）+ 旧串口日志 ----
ROOT_JUNK = ["bgm=IO7", "bgm=none (BGM pad disabled by config)", "-3.6dB", "0", "0.20g", "4", "7", "7）"]
KEEP_SERIAL_PREFIX = "_serial-prep-"          # 今晚第一项跑的日志留着；其余旧日志删
KEEP_SERIAL_TAIL = ("20261005",)


def rsize(p: Path) -> int:
    if p.is_file():
        return p.stat().st_size
    t = 0
    for root, _dirs, files in os.walk(p):
        for f in files:
            try:
                t += os.path.getsize(os.path.join(root, f))
            except OSError:
                pass
    return t


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--go", action="store_true")
    go = args = ap.parse_args().go

    if not str(A).startswith("C:\\AITOY"):
        sys.exit("路径守卫失败")
    plan = []          # (kind, path, size)

    for name in DEL_BUILDS:
        p = XZ / name
        if p.is_dir():
            if name in KEEP_BUILDS:
                sys.exit(f"[停] 守卫：{name} 在保留名单里")
            plan.append(("dir", p, rsize(p)))
    for p in DEL_FILES:
        if p.is_file():
            plan.append(("file", p, rsize(p)))
    for p in DEL_DIRS:
        if p.is_dir():
            plan.append(("dir", p, rsize(p)))
    for d in MP3_DIRS:
        if d.is_dir():
            n = s = 0
            for f in d.rglob("*.mp3"):
                n += 1
                s += f.stat().st_size
            if n:
                plan.append(("mp3", d, s, n))
    if PACKS.is_dir():
        bins = list(PACKS.glob("*.bin"))
        if bins:
            plan.append(("bins", PACKS, sum(b.stat().st_size for b in bins), len(bins)))
    for name in DEL_TMP:
        p = TMP / name
        if p.exists():
            plan.append(("tmp", p, rsize(p)))
    for name in ROOT_JUNK:
        p = A / name
        if p.exists():
            plan.append(("junk", p, rsize(p)))
    for p in A.glob("_serial-*.log"):
        keep = p.name.startswith(KEEP_SERIAL_PREFIX) and any(t in p.name for t in KEEP_SERIAL_TAIL)
        if not keep:
            plan.append(("serial", p, rsize(p)))

    total = sum(x[2] for x in plan)
    print(f"{'（干跑）' if not go else ''}将清理 {len(plan)} 项，合计 {total / 1024 / 1024:.1f} MB：")
    for item in plan:
        kind, p, s = item[0], item[1], item[2]
        extra = f"，{item[3]} 个文件" if len(item) > 3 else ""
        try:
            rel = p.relative_to(A)
        except ValueError:
            rel = p
        print(f"  [{kind}] {rel}  {s / 1024 / 1024:>8.1f} MB{extra}")
    if not go:
        print("\n[干跑结束] 落盘： python cleanup_aitoy.py --go")
        return

    freed = 0
    for item in plan:
        kind, p = item[0], item[1]
        if kind == "mp3":
            for f in p.rglob("*.mp3"):
                freed += f.stat().st_size
                f.unlink()
        elif kind == "bins":
            for b in p.glob("*.bin"):
                freed += b.stat().st_size
                b.unlink()
        elif kind in ("dir", "tmp"):
            freed += item[2]
            if p.is_dir():
                shutil.rmtree(p)
            else:
                p.unlink()
        else:
            freed += item[2]
            p.unlink()
    # 复核
    left = []
    for item in plan:
        p = Path(item[1])
        if item[0] == "mp3":
            if any(p.rglob("*.mp3")):
                left.append(str(p))
        elif item[0] == "bins":
            if any(p.glob("*.bin")):
                left.append(str(p))
        elif p.exists():
            left.append(str(p))
    print(f"\n[完成] 释放 {freed / 1024 / 1024:.1f} MB"
          + ("" if not left else f"；有 {len(left)} 项没删掉：{left[:3]}"))


if __name__ == "__main__":
    main()
