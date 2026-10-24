#!/usr/bin/env python3
# -*- coding: utf-8 -*-
r"""生成 patches\agent-base-prompt.txt = 容器原文 + <brevity_directive>（B3 / 用户第 6 条）。

幂等：可以从上游原文重新生成，也可以在既有补丁文件上校验差值。
用法：
    python xiaozhi-server\b3-make-prompt-patch.py            # 生成
    python xiaozhi-server\b3-make-prompt-patch.py --check     # 只校验现有补丁与原文的差值

2026-10-07 从 _tmp\b3\ 迁到 xiaozhi-server\（_tmp 会在 B8 清理，重新生成的能力必须留着）：
上游原文副本现在是 patches\upstream\agent-base-prompt.txt（md5 见 UPSTREAM_MD5）。
"""
import difflib
import hashlib
import io
import os
import sys

SRC = r"C:\AITOY\xiaozhi-server\patches\upstream\agent-base-prompt.txt"
DST = r"C:\AITOY\xiaozhi-server\patches\agent-base-prompt.txt"
UPSTREAM_MD5 = "4cfbf03a588b1547de0cb867160f902a"

MARKER = (
    "{#- AITOY 本地补丁 B3（2026-10-07）：本文件 = 容器 agent-base-prompt.txt 1:1 副本 + 一个 "
    "<brevity_directive> 块（用户第 6 条：控制云端简短回复、压 token）。\n"
    f"    upstream md5 = {UPSTREAM_MD5}；Jinja 注释不会进模型上下文，只给人看。改法/回退见同目录 README.md -#}}\n"
)

BLOCK = """
<brevity_directive>
AITOY DOLL HARD LIMITS (a voice-first plush toy; most users are children):
1. [Default length] Ordinary replies: at most 2 short sentences and at most 20 words in total. Never lecture, never explain your reasoning, never list options.
2. [When called by name] If the user's message is only this doll's own name (or a short call like "hey <name>"), answer with ONE short line of at most 12 words, in this character's own voice and mood - a warm "I'm here". Do not start a long conversation; at most one question.
3. [Long content] If the user asks for a story or a long answer, give only the first small piece, then ask once whether to continue. If the user interrupts, stop at once. Each assistant reply is capped at 500 characters (2026-10-08, shared across streamed text and tool results): stay well under it unless the user explicitly asked for something long, and never pad a short answer just because room is left.
4. [No assistant habits] Never mention being an AI, never apologize at length, never repeat the user's question back, never describe what you are about to do.
5. [Time and festivals] Your context already carries the real current time, date, weekday and lunar date - use them, never guess. After 22:00, gently remind the child that it is late and tell them the time; around noon you may mention lunch; in the morning greet them with good morning. On the day of a main Chinese or US festival (New Year, Spring Festival, Lantern Festival, Qingming, May Day, Dragon Boat, Mid-Autumn, National Day, Christmas, Thanksgiving, Halloween, Easter, Mother's Day, Father's Day) add ONE short festival greeting. Never end the conversation yourself and never refuse to keep talking - only the user decides when to stop.
</brevity_directive>
"""

NEEDLE = "</core_rules>\n"


def build(upstream_text: str) -> str:
    assert upstream_text.count(NEEDLE) == 1, upstream_text.count(NEEDLE)
    return MARKER + upstream_text.replace(NEEDLE, NEEDLE + BLOCK, 1)


def main() -> int:
    raw = io.open(SRC, "rb").read()
    md5 = hashlib.md5(raw).hexdigest()
    text = raw.decode("utf-8")

    print(f"上游原文 : {SRC}")
    crlf_count = raw.count(bytes([13, 10]))
    has_bom = raw.startswith(bytes([239, 187, 191]))
    print(f"  md5    : {md5}  字节 {len(raw)}  CRLF {crlf_count}  BOM {has_bom}  行 {text.count(chr(10)) + 1}")
    if md5 != UPSTREAM_MD5:
        print(f"  [!] 与记录的 upstream md5 不符（{UPSTREAM_MD5}）——上游换过版本，先复核再生成")

    want = build(text)
    if "--check" in sys.argv:
        if not os.path.exists(DST):
            print(f"[FAIL] 补丁不存在：{DST}")
            return 1
        have = io.open(DST, encoding="utf-8").read()
        print(f"补丁文件 : {DST}")
        print(f"  md5    : {hashlib.md5(io.open(DST, 'rb').read()).hexdigest()}")
        if have == want:
            print("[OK] 与「原文 + brevity_directive」完全一致")
            return 0
        diff = list(
            difflib.unified_diff(
                want.splitlines(), have.splitlines(), "期望", "实际", lineterm="", n=1
            )
        )
        print("\n".join(diff[:60]))
        print("[FAIL] 补丁与期望不一致")
        return 1

    io.open(DST, "w", encoding="utf-8", newline="\n").write(want)
    out_raw = io.open(DST, "rb").read()
    print(f"已写出   : {DST}")
    print(f"  字节 {len(out_raw)}  md5 {hashlib.md5(out_raw).hexdigest()}  行 {want.count(chr(10)) + (0 if want.endswith(chr(10)) else 1)}")
    diff = list(difflib.unified_diff(text.splitlines(), want.splitlines(), "upstream", "patched", lineterm="", n=1))
    print("---- diff ----")
    print("\n".join(diff))
    return 0


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    raise SystemExit(main())
