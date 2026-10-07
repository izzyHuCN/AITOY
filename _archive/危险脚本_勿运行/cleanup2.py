# -*- coding: utf-8 -*-
"""清理第二轮（2026-10-05 深夜，用户："这么多试听文件/中间产物/测试文件…非必要的都删，
   测试清单别删"）。按**文件大小口径**（资源管理器"大小"）执行。

   删：两个 .mimosa 扫描缓存 / 7 个固件 build 目录 / esp-adf（1.17 GB，玩偶线不用）/
       试听包（音色试听4/5/10/11/12/13、火山探测_20260926/0927）/ 过时 md（4 篇）+ 过时 bat（4+2 个）/
       _tmp 的历史证据（binbase/_baseline_bins 等）/ doll-voice 的 _regen-*.csv 堆
   留：135套验收清单、开发指南、交接文档、交接进度、云端迁移、规模方案、自建侧说明、批量烧录_怎么用、
       测试板台账、工具链 bat（build-*/flash-*/install-*/rebuild-*/esp-idf-cmd/monitor/doll-test/make-delivery-all）、
       _tmp\flutter_setup（app 工具链）、_tmp\sieve、_tmp\render（唯一 PDF）、docgen、epro2、BGM素材、_dist、筛选工程_交接

   python cleanup2.py          # 干跑
   python cleanup2.py --go
"""
import argparse
import json
import os
import shutil
import sys
from pathlib import Path

A = Path(r"C:\AITOY")
XZ = A / "esp-spot" / "example" / "xiaozhi_wakeword_up"
TMP = A / "_tmp"
DV = A / "doll-voice"

# ① 扫描器缓存（可重建；含 finding-ledger/history/reports）
DEL_CACHE = [A / ".mimosa", XZ / ".mimosa", A / "xiaozhi-server" / ".mimosa"]

# ② 固件 build 目录（全删；要烧哪档 10~15 分钟重编）
DEL_BUILDS = ["build-console", "build-console-en", "build-skeleton_r31", "build-skeleton_r32",
              "build-bear_r33", "build-dachshund_r34", "build-broom_r35"]

# ③ ADF 框架（git clone，可恢复：clone 回来 + 跑 install-vendored.bat 打补丁）；
#    两个 bat **保留**当恢复工具，不删。
DEL_ADF = [A / "esp-adf"]

# ④ 试听包（先搬记录，见 save_records()）
DEL_AUDITION = [A / "音色试听4_火山", A / "音色试听5_火山", A / "音色试听10_新角色9槽_20260928",
                A / "音色试听11_新角色5款15槽_20261005", A / "音色试听12_第8轮补选_20261005",
                A / "音色试听13_第9轮_r32zh_en_20261005",
                A / "火山探测_20260926", A / "火山探测_20260927"]
# 搬去 doll-voice\_选音色记录\ 的（相对路径 -> 新文件名）
RECORDS = [
    ("火山探测_20260926/可用音色.csv", "可用音色_74_20260926.csv"),
    ("火山探测_20260927/可用音色.csv", "可用音色_西语扩池_20260927.csv"),
    ("音色试听11_新角色5款15槽_20261005/定稿_第7轮选择.csv", "定稿_第7轮选择.csv"),
    ("音色试听11_新角色5款15槽_20261005/定稿_第7-8轮选择.csv", "定稿_第7-8轮选择.csv"),
]

# ⑤ 过时 md / bat（都不在当前工具链与文档的引用里；ADF 两个已在③）
DEL_DOCS = ["下一步任务_新增8角色_提示词.md", "新角色设计稿_20260927.md",
            "音色与BGM定稿_20260926.md", "音频体积核算_20260926.md", "触摸灵敏度调试.md"]
DEL_BATS = ["run-christmas.bat", "run-doll-ai.bat", "run-test.bat", "start-server.bat"]

# ⑥ _tmp 历史证据与垃圾（唯一副本的 render/docgen/epro2、app 工具链 flutter_setup、sieve 都留着）
DEL_TMP = ["binbase-20261003", "_baseline_bins", "loprofile", "ppcheck", "stale-temps",
           "_dry_verify", "_dry_verify_santa", "lo-install", ".mimosa", "ps1bak"]

# ⑦ doll-voice 中间物
DEL_DV_GLOB = ["_regen-*.csv"]


def rsize(p: Path) -> int:
    if p.is_file():
        return p.stat().st_size
    t = 0
    for root, _d, files in os.walk(p):
        for f in files:
            try:
                t += os.path.getsize(os.path.join(root, f))
            except OSError:
                pass
    return t


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--go", action="store_true")
    go = ap.parse_args().go
    plan = []

    for p in DEL_CACHE:
        if p.exists():
            plan.append(("缓存", p, rsize(p)))
    for n in DEL_BUILDS:
        p = XZ / n
        if p.is_dir():
            plan.append(("build", p, rsize(p)))
    for p in DEL_ADF:
        if p.exists():
            plan.append(("ADF", p, rsize(p)))
    for p in DEL_AUDITION:
        if p.exists():
            plan.append(("试听", p, rsize(p)))
    for n in DEL_DOCS:
        p = A / n
        if p.is_file():
            plan.append(("md", p, rsize(p)))
    for n in DEL_BATS:
        p = A / n
        if p.is_file():
            plan.append(("bat", p, rsize(p)))
    for n in DEL_TMP:
        p = TMP / n
        if p.exists():
            plan.append(("_tmp", p, rsize(p)))
    for g in DEL_DV_GLOB:
        for p in sorted(DV.glob(g)):
            plan.append(("doll-voice", p, rsize(p)))
    p = DV / "__pycache__"
    if p.exists():
        plan.append(("doll-voice", p, rsize(p)))
    p = DV / "_es-candidates.csv"
    if p.is_file():
        plan.append(("doll-voice", p, rsize(p)))
    p = DV / "_packs-summary.csv"
    if p.is_file():
        plan.append(("doll-voice", p, rsize(p)))
    p = DV / "packs"
    if p.is_dir() and not any(p.iterdir()):
        plan.append(("doll-voice", p, 0))

    total = sum(x[2] for x in plan)
    print(f"{'（干跑）' if not go else ''}第二轮将清理 {len(plan)} 项，合计 {total / 1024 / 1024:.1f} MB（文件大小口径）：")
    for kind, p, s in plan:
        print(f"  [{kind}] {p.relative_to(A)}  {s / 1024 / 1024:>8.1f} MB")
    if not go:
        print("\n[干跑结束] python cleanup2.py --go")
        return

    # 先搬选音色记录（唯一要留的证据）
    rec = DV / "_选音色记录"
    rec.mkdir(parents=True, exist_ok=True)
    moved = []
    for rel, newname in RECORDS:
        src = A / rel
        if src.is_file():
            shutil.copy2(src, rec / newname)
            moved.append(newname)
    print(f"\n[搬移] 选音色记录 -> {rec}：{moved}")

    freed = 0
    def force_rm(p: Path, s: int):
        """删目录：先清只读位（git 包文件在 Windows 上是只读的）"""
        import stat as _stat

        def _one(fn, path, _exc):
            try:
                os.chmod(path, _stat.S_IWRITE)
                fn(path)
            except OSError as e:
                print(f"    [警告] 删不掉 {path}：{e}")

        shutil.rmtree(p, onexc=_one)

    for kind, p, s in plan:
        if p.is_dir():
            force_rm(p, s)
        elif p.is_file():
            try:
                p.unlink()
            except PermissionError:
                import stat as _stat
                os.chmod(p, p.stat().st_mode | _stat.S_IWRITE)
                p.unlink()
        else:
            continue
        freed += s
    left = [str(p) for _k, p, _s in plan if p.exists()]
    print(f"[完成] 释放 {freed / 1024 / 1024:.1f} MB（文件口径）；未删掉的：{left if left else '无'}")


if __name__ == "__main__":
    main()
