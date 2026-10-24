#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""AITOY 唤醒词一致性校验（B3，2026-10-07）

校验"三处唤醒词是同一个名字"：

    doll-voice\\voices.json 的 wake   ->   资源包 index.json 的 commands[].command
                                      ->   xiaozhi-server\\patches\\aitoy_wake_words.json 的键

任何一处改了另两处没跟上，服务端就会认不出"它被叫了"（掉进"当成孩子说的话"分支），
或者设备唤醒了但云端当没听见 —— 这个脚本就是那条链子的卡尺。

资源包容器格式（与 doll-voice\\verify-pack-contents.py 同源）：
    u32 count | u32 checksum | u32 body_len
    count × ( name[32] | size u32 | offset u32 | w u16 | h u16 )   # 每行 44 B
    body[...]                                                      # 段体前 2 字节 \\x5a\\x5a

用法：
    python tools\\check-wake-words.py [--packs DIR] [--table FILE]
exit 0 = 全一致；exit 1 = 有对不上的（逐条打印）。
"""

from __future__ import annotations

import argparse
import io
import json
import os
import re
import struct
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DEFAULT_PACKS = os.path.join(ROOT, "doll-voice", "packs")
DEFAULT_TABLE = os.path.join(ROOT, "xiaozhi-server", "patches", "aitoy_wake_words.json")
DEFAULT_VOICES = os.path.join(ROOT, "doll-voice", "voices.json")
# 唤醒阈值（包内 index.json 的 multinet_model.threshold）的真源就是打包脚本的参数：
# 固件的 CONFIG_CUSTOM_WAKE_WORD_THRESHOLD 只在“没有资源包”时生效，装了包就以包里的为准。
DEFAULT_BUILD_PACK = os.path.join(ROOT, "doll-voice", "build-pack.ps1")

NAME_LEN = 32
ROW_LEN = 44  # name[32] + size(4) + offset(4) + w(2) + h(2)
HEAD_LEN = 12

FULL_WIDTH_PUNCTUATIONS = "！＂＃＄％＆＇（）＊＋，－。／：；＜＝＞？＠［＼］＾＿｀｛｜｝～"
HALF_WIDTH_PUNCTUATIONS = "!\"#$%&'()*+,-./:;<=>?@[\\]^_`{|}~"
SPACES = " \u3000"


def normalize(text: str) -> str:
    out = [
        ch
        for ch in text
        if ch not in FULL_WIDTH_PUNCTUATIONS
        and ch not in HALF_WIDTH_PUNCTUATIONS
        and ch not in SPACES
    ]
    return "".join(out).lower()


def read_pack_index(pack_path: str):
    """从资源包里取出 index.json（返回 dict）或 None。"""
    with io.open(pack_path, "rb") as fh:
        head = fh.read(HEAD_LEN)
        if len(head) < HEAD_LEN:
            return None
        count, _checksum, body_len = struct.unpack("<III", head)
        table = fh.read(count * ROW_LEN)
        entries = {}
        for i in range(count):
            row = table[i * ROW_LEN : (i + 1) * ROW_LEN]
            name = row[:NAME_LEN].split(b"\x00", 1)[0].decode("utf-8", "replace")
            size, offset, _w, _h = struct.unpack("<IIHH", row[NAME_LEN:])
            entries[name] = (size, offset)
        if "index.json" not in entries:
            return None
        size, offset = entries["index.json"]
        fh.seek(HEAD_LEN + count * ROW_LEN + offset)
        blob = fh.read(size + 2)
    if blob[:2] == b"\x5a\x5a":
        blob = blob[2:]
    text = blob.decode("utf-8", "replace")
    return json.JSONDecoder().raw_decode(text)[0]


def read_builder_threshold(path: str):
    """从 build-pack.ps1 里读 [int]$Threshold = NN，返回 NN/100（读不到返回 None）。"""
    try:
        with io.open(path, encoding="utf-8") as fh:
            for line in fh:
                stripped = line.strip()
                if stripped.startswith("#"):
                    continue
                match = re.search(r"\[int\]\$Threshold\s*=\s*(\d+)", stripped)
                if match:
                    return int(match.group(1)) / 100.0
    except OSError:
        pass
    return None


def main() -> int:
    for stream in (sys.stdout, sys.stderr):
        try:
            stream.reconfigure(encoding="utf-8", errors="replace")
        except Exception:
            pass

    ap = argparse.ArgumentParser(description="校验唤醒词三处一致")
    ap.add_argument("--packs", default=DEFAULT_PACKS)
    ap.add_argument("--table", default=DEFAULT_TABLE)
    ap.add_argument("--voices", default=DEFAULT_VOICES)
    ap.add_argument("--limit", type=int, default=0, help="只查前 N 个包（调试用）")
    ap.add_argument("--build-pack", default=DEFAULT_BUILD_PACK, help="读期望阈值的打包脚本")
    ap.add_argument("--expect-threshold", type=float, default=None,
                    help="期望的包内唤醒阈值（缺省从 build-pack.ps1 读）")
    args = ap.parse_args()

    expect_threshold = args.expect_threshold
    if expect_threshold is None:
        expect_threshold = read_builder_threshold(args.build_pack)
    if expect_threshold is None:
        print("[FAIL] 无法读取打包默认唤醒阈值，不能跳过阈值检查")
        return 1

    with io.open(args.table, encoding="utf-8") as fh:
        table = json.load(fh)
    keys = set(table["map"].keys())

    with io.open(args.voices, encoding="utf-8") as fh:
        voices = json.load(fh)

    packs = sorted(
        os.path.join(args.packs, f)
        for f in os.listdir(args.packs)
        if f.endswith("-assets.bin")
    ) if os.path.isdir(args.packs) else []
    if args.limit:
        packs = packs[: args.limit]
    if not packs:
        print(f"[FAIL] {args.packs} 下没有 *-assets.bin")
        return 1

    bad: list[str] = []
    if not args.limit:
        expected_names = {f"{role}-{lang}-assets.bin" for role in voices
                          if not role.startswith("_") for lang in ("zh", "en", "es")}
        actual_names = {os.path.basename(p) for p in packs}
        for name in sorted(expected_names - actual_names):
            bad.append(f"缺少资源包 {name}")
        for name in sorted(actual_names - expected_names):
            bad.append(f"未知资源包 {name}")
    checked = 0
    thr_ok = 0
    thr_values: dict[float, int] = {}
    for pack in packs:
        role_lang = os.path.basename(pack)[: -len("-assets.bin")]  # <role>-<lang>
        role, _, lang = role_lang.rpartition("-")
        idx = read_pack_index(pack)
        if idx is None:
            bad.append(f"{role_lang}: 读不出 index.json")
            continue
        mn = idx.get("multinet_model") or {}
        if expect_threshold is not None:
            got_thr = mn.get("threshold")
            if isinstance(got_thr, (int, float)):
                thr_values[round(float(got_thr), 4)] = thr_values.get(round(float(got_thr), 4), 0) + 1
                if abs(float(got_thr) - expect_threshold) > 1e-6:
                    bad.append(
                        f"{role_lang}: 包内 threshold={got_thr} != 期望 {expect_threshold:.2f}"
                        f"（build-pack.ps1 的参数；包是旧值时重打即可）"
                    )
                else:
                    thr_ok += 1
            else:
                bad.append(f"{role_lang}: index.json 没有 multinet_model.threshold")
        cmds = [c for c in (mn.get("commands") or []) if c.get("action") == "wake"]
        if not cmds:
            bad.append(f"{role_lang}: index.json 里没有 action=wake 的命令词")
            continue
        expected = (voices.get(role, {}) or {}).get(lang) or {}
        for c in cmds:
            checked += 1
            cmd = c.get("command", "")
            disp = c.get("text", "")
            # 设备发的是 text（custom_wake_word.cc:174），服务端只会看到它 ⇒ 必须在表里
            text_key = normalize(disp or "")
            if text_key not in keys:
                bad.append(f"{role_lang}: 包内 text={disp!r} -> {text_key!r} 不在服务端表里")
            want_disp = expected.get("wake_display", "")
            if want_disp and normalize(want_disp) != text_key:
                bad.append(f"{role_lang}: 包内 text={disp!r} != voices.json {want_disp!r}")
            # command 只留在板子上做声学匹配，但必须与 voices.json 同步（不同步 = 包旧了）
            want_cmd = expected.get("wake", "")
            if want_cmd and normalize(want_cmd) != normalize(cmd or ""):
                bad.append(f"{role_lang}: 包内 command={cmd!r} != voices.json {want_cmd!r}")

    print(f"资源包        : {len(packs)} 个（{args.packs}）")
    print(f"唤醒词条目    : {checked} 条")
    print(f"服务端表键    : {len(keys)} 个（{os.path.basename(args.table)}）")
    if expect_threshold is not None:
        spread = "、".join(f"{v:.2f}×{n}" for v, n in sorted(thr_values.items()))
        tail = f" · 实际分布 {spread}" if len(thr_values) > 1 else ""
        print(f"唤醒阈值      : 期望 {expect_threshold:.2f}（{os.path.basename(args.build_pack)}）"
              f" · 符合 {thr_ok}/{len(packs)} 个包{tail}")
    if bad:
        print(f"[FAIL] {len(bad)} 处不一致：")
        for line in bad[:40]:
            print("    " + line)
        if len(bad) > 40:
            print(f"    ...（共 {len(bad)} 条）")
        return 1
    print("[OK] 三处唤醒词完全一致")
    return 0


if __name__ == "__main__":
    sys.exit(main())
