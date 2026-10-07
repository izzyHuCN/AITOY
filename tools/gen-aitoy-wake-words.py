#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""AITOY 服务端唤醒词表生成器（B3，2026-10-07）

把 doll-voice\\voices.json 里 50 角色 × 3 语的唤醒词，生成服务端补丁要用的查表：

    xiaozhi-server\\patches\\aitoy_wake_words.json

服务端 patches\\listenMessageHandler.py 收到设备的 wake detect 时用它：
  1) 认出"这就是本玩偶的名字"（否则会掉进"当成孩子说的话"分支）；
  2) 用展示名（wake_display）当那句问候语，让 LLM 用角色口吻回一句短话。

为什么键要归一化：服务端 core/utils/util.py 的 remove_punctuation_and_length()
会删掉**所有半/全角标点与空格**，所以：

    "christmas skeleton"  -> "christmasskeleton"
    "sheng dan xue ren"   -> "shengdanxueren"

本脚本的 normalize() 必须与那个函数保持同一套字符集（另外统一成小写）。
改唤醒词后（例如 tools\\fix-wake-words.py 加了 "christmas " 前缀）要重跑本脚本。

用法：
    python tools\\gen-aitoy-wake-words.py           # 生成/更新表
    python tools\\gen-aitoy-wake-words.py --check   # 只校验：表与 voices.json 是否一致（exit 1 = 不一致）
"""

from __future__ import annotations

import argparse
import hashlib
import io
import json
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
VOICES_JSON = os.path.join(ROOT, "doll-voice", "voices.json")
OUT_JSON = os.path.join(ROOT, "xiaozhi-server", "patches", "aitoy_wake_words.json")

# 与服务端 core/utils/util.py: remove_punctuation_and_length() 同规则
FULL_WIDTH_PUNCTUATIONS = "！＂＃＄％＆＇（）＊＋，－。／：；＜＝＞？＠［＼］＾＿｀｛｜｝～"
HALF_WIDTH_PUNCTUATIONS = "!\"#$%&'()*+,-./:;<=>?@[\\]^_`{|}~"
SPACES = " \u3000"

LANGS = ("zh", "en", "es")


def normalize(text: str) -> str:
    """删掉半/全角标点与空格，再统一小写。"""
    out = [
        ch
        for ch in text
        if ch not in FULL_WIDTH_PUNCTUATIONS
        and ch not in HALF_WIDTH_PUNCTUATIONS
        and ch not in SPACES
    ]
    return "".join(out).lower()


def build_table(voices_path: str) -> dict:
    with io.open(voices_path, encoding="utf-8") as fh:
        voices = json.load(fh)

    roles = [k for k in voices.keys() if not k.startswith("_")]
    # key -> {lang: display}（同一个名字三种语言的写法不同，服务端按 TTS language 选）
    #
    # 为什么只收 display 键（= index.json 的 text）：
    #   固件 custom_wake_word.cc:174 `last_detected_wake_word_ = command.text;`
    #   ⇒ 设备真正发上来的永远是 **text**（voices.json 的 wake_display，中文角色就是
    #   汉字）；multinet 只拿 command 做本地声学匹配，那串从不离开板子。
    #   曾经把 command 也塞进表里 → "christmas skeleton"（command）与
    #   "Christmas Skeleton"（skeleton_r31 的 display）归一化后都是
    #   "christmasskeleton" 撞成一个键，服务端把 skeleton_r31 叫成 "Skeleton"。
    #   ⇒ command 只用来做体检（写进 rows / command_keys），不进 map。
    table: dict[str, dict[str, str]] = {}
    display_keys: dict[str, list[str]] = {}
    command_keys: dict[str, list[str]] = {}
    rows: list[dict] = []

    for role in roles:
        for lang in LANGS:
            entry = voices.get(role, {}).get(lang)
            if not isinstance(entry, dict):
                continue
            wake = (entry.get("wake") or "").strip()
            display = (entry.get("wake_display") or "").strip()
            if not wake and not display:
                continue
            wake_key = normalize(wake) if wake else ""
            display_key = normalize(display) if display else ""
            if display_key:
                table.setdefault(display_key, {})
                # 同一语言同一键必须是同一个写法，冲突要显式记下来
                table[display_key].setdefault(lang, display)
                display_keys.setdefault(display_key, []).append(f"{role}/{lang}")
            if wake_key:
                command_keys.setdefault(wake_key, []).append(f"{role}/{lang}")
            rows.append(
                {
                    "role": role,
                    "lang": lang,
                    "wake": wake,
                    "wake_display": display,
                    "display_key": display_key,
                    "command_key": wake_key,
                }
            )

    table = {
        k: {lg: v[lg] for lg in LANGS if lg in v} for k, v in sorted(table.items())
    }
    multi = {k: v for k, v in table.items() if len(set(v.values())) > 1}
    # 同一语言的同一个 display 键被两个不同写法抢（真歧义，服务端只能随便挑一个）
    conflict = {}
    for k, roles_hit in display_keys.items():
        langs = {}
        for item in rows:
            if item["display_key"] != k:
                continue
            langs.setdefault(item["lang"], set()).add(item["wake_display"])
        bad = {lg: sorted(v) for lg, v in langs.items() if len(v) > 1}
        if bad:
            conflict[k] = {"roles": roles_hit, "display_by_lang": bad}

    return {
        "generated_by": "tools/gen-aitoy-wake-words.py",
        "source": "doll-voice/voices.json",
        "source_md5": hashlib.md5(io.open(voices_path, "rb").read()).hexdigest(),
        "normalize_rule": (
            "同 core/utils/util.py: remove_punctuation_and_length()："
            "删除半/全角标点与空格，再统一小写"
        ),
        "key_source": (
            "= 资源包 index.json 的 text 字段（设备实际发来的串，见 "
            "custom_wake_word.cc:174）；command 键只做体检、不进 map（撞键会串名）"
        ),
        "count": len(table),
        "rows": rows,
        "map": table,
        "same_key_multi_display": multi,
        "conflicts": conflict,
        "command_keys": {k: v for k, v in sorted(command_keys.items()) if k not in table},
    }


def render(data: dict) -> str:
    # 键排序 + 中文不转义，保证可 diff；行尾与同目录 voice_fx.json 保持一致（生成时按该文件的 EOL）
    body = json.dumps(data, ensure_ascii=False, indent=2, sort_keys=False)
    ref = os.path.join(os.path.dirname(OUT_JSON), "voice_fx.json")
    eol = "\r\n"
    if os.path.exists(ref):
        with io.open(ref, "rb") as fh:
            head = fh.read(4096)
        if b"\r\n" not in head:
            eol = "\n"
    return eol.join(body.split("\n")) + eol


def main() -> int:
    # 唤醒词里有中文/西语，Windows 控制台默认 GBK 会 UnicodeEncodeError
    for stream in (sys.stdout, sys.stderr):
        try:
            stream.reconfigure(encoding="utf-8", errors="replace")
        except Exception:
            pass

    ap = argparse.ArgumentParser(description="生成/校验服务端唤醒词表")
    ap.add_argument("--check", action="store_true", help="只校验，不写文件")
    ap.add_argument("--voices", default=VOICES_JSON, help="voices.json 路径")
    args = ap.parse_args()

    if not os.path.exists(args.voices):
        print(f"[FAIL] 找不到 {args.voices}")
        return 1

    data = build_table(args.voices)
    wanted = render(data)

    keys = list(data["map"].keys())
    print(f"角色数        : {len(set(r['role'] for r in data['rows']))}")
    print(f"角色×语条目   : {len(data['rows'])}")
    print(f"唯一唤醒键    : {data['count']}（全部来自 display = 设备实发串）")
    print(f"同名多语言    : {len(data['same_key_multi_display'])} 个键")
    for k, v in list(data["same_key_multi_display"].items())[:6]:
        print(f"    {k}: {v}")
    print(f"真歧义(同语同键不同写法): {len(data['conflicts'])} 个")
    for k, v in list(data["conflicts"].items())[:6]:
        print(f"    {k}: {v['display_by_lang']} <- {'、'.join(v['roles'])}")
    print(f"未进表的 command 键    : {len(data['command_keys'])} 个（只体检用，防串名）")
    print(f"样例          : {keys[:3]} ... {keys[-3:]}")

    if args.check:
        if not os.path.exists(OUT_JSON):
            print(f"[FAIL] {OUT_JSON} 不存在，先跑一次不带 --check 的生成")
            return 1
        with io.open(OUT_JSON, encoding="utf-8", newline="") as fh:
            current = fh.read()
        if current.replace("\r\n", "\n") != wanted.replace("\r\n", "\n"):
            print("[FAIL] 表与 voices.json 不一致（唤醒词改过？重跑不带 --check 的生成）")
            return 1
        print("[OK] 表与 voices.json 一致")
        return 0

    os.makedirs(os.path.dirname(OUT_JSON), exist_ok=True)
    with io.open(OUT_JSON, "w", encoding="utf-8", newline="") as fh:
        fh.write(wanted)
    print(f"[OK] 已写出 {OUT_JSON}（{len(wanted.encode('utf-8'))} B）")
    return 0


if __name__ == "__main__":
    sys.exit(main())
