#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""B3 · 唤醒词表体检与修正（只改 doll-voice\\voices.json 的 wake 字段）。

背景（计划 §2.4 规则 4）：唤醒词至少两个词，且不能与本角色台词撞。
实测 23 条 en/es 唤醒词是单字（cookie / rabbit / snowman / skeleton），
在 multinet 上误触发率高，本脚本按"族内一致性"规则统一补成 `christmas <名字>`——
注意 en 的 wake_display 本来就叫 "Christmas Cookie" / "Christmas Rabbit" /
"Christmas Snowman"，所以补前缀后**设备听的词和孩子/App 看到的词一致**。

规则：
  * 只处理 en / es 两条（zh 是拼音串，实测都 >=2 音节；es 走 en 模型，故与 en 同短语）。
  * wake 里没有空格（单词）-> "christmas " + wake。
  * 结果里有两个及以上词 -> 不动（幂等：重跑不产生变化）。
  * 自带"自激"检查：新短语若出现在该角色该语言的 lines.json 里就报警（演练计划 §2.4）。

用法：
    python tools\\fix-wake-words.py            # 演练（dry-run，只报告不写）
    python tools\\fix-wake-words.py --apply    # 真写 voices.json
"""
import argparse
import io
import json
import os
import sys

sys.stdout.reconfigure(encoding="utf-8", errors="replace")

VOICES = r"C:\AITOY\doll-voice\voices.json"
ROLE_DIR = r"C:\AITOY\doll-voice"
LANGS = ("en", "es")


def flatten_strings(node, out):
    if isinstance(node, str):
        out.append(node)
    elif isinstance(node, dict):
        for v in node.values():
            flatten_strings(v, out)
    elif isinstance(node, list):
        for v in node:
            flatten_strings(v, out)


def role_lines_text(role, lang):
    p = os.path.join(ROLE_DIR, role, lang, "lines.json")
    if not os.path.exists(p):
        return None
    try:
        data = json.load(io.open(p, encoding="utf-8"))
    except Exception as exc:  # noqa: BLE001
        return "<<unreadable: %s>>" % exc
    strs = []
    flatten_strings(data, strs)
    return "\n".join(strs).lower()


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--apply", action="store_true", help="真的写回 voices.json（缺省只演练）")
    args = ap.parse_args()

    raw = io.open(VOICES, encoding="utf-8").read()
    data = json.loads(raw)

    changes = []
    unchanged = 0
    warnings = []
    for role, langs in data.items():
        if role.startswith("_") or not isinstance(langs, dict):
            continue
        for lang in LANGS:
            slot = langs.get(lang)
            if not isinstance(slot, dict):
                continue
            wake = slot.get("wake")
            if not isinstance(wake, str) or not wake.strip():
                continue
            if " " in wake.strip():
                unchanged += 1
                continue
            new = "christmas " + wake.strip()
            changes.append((role, lang, wake, new, slot.get("wake_display")))
            text = role_lines_text(role, lang)
            if text is None:
                warnings.append("%s/%s: lines.json 不存在" % (role, lang))
            elif new in text:
                warnings.append("%s/%s: 新短语 %r 出现在该角色台词里（自激风险）" % (role, lang, new))

    print("=== 唤醒词体检（en/es 单字 → christmas <名字>）===")
    print("待改 %d 条 · 已是多词 %d 条" % (len(changes), unchanged))
    for role, lang, old, new, disp in changes:
        print("  %-14s %-3s %-12s -> %-22s (display=%s)" % (role, lang, old, new, disp))
    if warnings:
        print("--- 警告 ---")
        for w in warnings:
            print("  ! " + w)
    else:
        print("自激检查：新短语均未出现在对应台词里 ✓")

    if not changes:
        print("无需改动（幂等）")
        return 0
    if not args.apply:
        print("（演练模式，未写入；加 --apply 生效）")
        return 0

    for role, lang, old, new, _disp in changes:
        assert data[role][lang]["wake"] == old, (role, lang)
        data[role][lang]["wake"] = new

    out = json.dumps(data, indent=2, ensure_ascii=False) + "\n"
    # voices.json 在 git 里是 CRLF（git ls-files --eol 显示 i/crlf）；写 LF 会让整个文件
    # 变成 2054 行全改的假 diff，所以这里按 CRLF 落盘。
    io.open(VOICES, "w", encoding="utf-8", newline="\r\n").write(out)
    print("已写入 %s（CRLF）" % VOICES)
    return 0


if __name__ == "__main__":
    sys.exit(main())
