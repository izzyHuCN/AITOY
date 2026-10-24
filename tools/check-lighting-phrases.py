#!/usr/bin/env python
"""灯光口令一致性门禁：板侧本地口令、板侧动作白名单、云端路由表必须互相对得上。

单一真源不是另抄一份表，而是这三份真实源码；本脚本只做交叉校验，不生成代码。
任何一处改了效果名/口令而漏改另一侧，这里就会失败。
2026-10-12 起云端词表按语言拆分（LIGHT_GROUPS en/zh），本门禁同时断言**语言隔离**
（英文表不得含中文、中文表不得含拉丁字母），防跨语言劫持回归。
用法：python tools/check-lighting-phrases.py [--json]
退出码 0 = 一致，1 = 有不一致（逐条打印）。
"""
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
STRIP_CC = ROOT / "esp-spot/example/xiaozhi_wakeword_up/main/led/circular_strip.cc"
WAKE_CC = ROOT / "esp-spot/example/xiaozhi_wakeword_up/main/audio/wake_words/custom_wake_word.cc"
CLOUD_PY = ROOT / "xiaozhi-server/patches/aitoy_lighting.py"


def read(path):
    return path.read_text(encoding="utf-8", errors="replace")


def board_actions(text):
    match = re.search(r"bool CircularStrip::ApplyLighting\(.*?\n\}", text, re.S)
    if match is None:
        raise SystemExit("cannot locate ApplyLighting in circular_strip.cc")
    body = match.group(0)
    actions = set(re.findall(r'action\s*(?:==|!=)\s*"([a-z_]+)"', body))
    actions.discard("brightness_required")
    return actions


def board_colours(text):
    match = re.search(r"bool CircularStrip::ParseLightingColor\(.*?\n\}", text, re.S)
    if match is None:
        raise SystemExit("cannot locate ParseLightingColor in circular_strip.cc")
    return set(re.findall(r'name\s*==\s*"([a-z]+)"', match.group(0)))


def local_phrases(text):
    return re.findall(r'\{"([^"]+)",\s*"((?:lighting|pads):[a-z_]+)",\s*"(?:lighting|pads)"\}', text)


def local_cn_pairs(text):
    """板侧 cn 表条目：拼音 + 动作 + 行尾汉字注释（注释格式即与云端 zh 表的对照依据）。"""
    return re.findall(r'\{"([a-z ]+)",\s*"lighting:([a-z_]+)",\s*"lighting"\},\s*//\s*(\S+)', text)


def cloud_tables(text):
    """提取 LIGHT_GROUPS 的 en/zh 两张词表：{lang: {action: set(phrases)}}。"""
    match = re.search(r"\nLIGHT_GROUPS = \{\n(.*?)\n\}\n", text, re.S)
    if match is None:
        raise SystemExit("cannot locate LIGHT_GROUPS in aitoy_lighting.py")
    tables = {}
    for lang, block in re.findall(r'"(en|zh)": \{\n(.*?)\n    \},', match.group(1), re.S):
        groups = {}
        for action, content in re.findall(r'"([a-z_]+)":\s*\(([^)]*)\)', block):
            groups[action] = set(re.findall(r'"([^"]+)"', content))
        tables[lang] = groups
    if set(tables) != {"en", "zh"}:
        raise SystemExit(f"LIGHT_GROUPS must contain exactly en/zh, found: {sorted(tables)}")
    return tables


def cloud_colours(text):
    match = re.search(r"COLORS = \{(.*?)\}", text)
    if match is None:
        raise SystemExit("cannot locate COLORS in aitoy_lighting.py")
    return dict(re.findall(r'"([a-z]+)":\s*"([^"]+)"', match.group(1)))


def main():
    strip, wake, cloud = read(STRIP_CC), read(WAKE_CC), read(CLOUD_PY)
    actions = board_actions(strip)
    colours_board = board_colours(strip)
    colours_cloud = cloud_colours(cloud)
    tables = cloud_tables(cloud)
    cloud_actions = set()
    for groups in tables.values():
        cloud_actions |= set(groups)
    cloud_actions |= set(re.findall(r'"action":\s*"([a-z_]+)"', cloud))
    cn_pairs = local_cn_pairs(wake)
    cn_pinyin = {pinyin for pinyin, _, _ in cn_pairs}
    # 拼音条目由"注释↔云端 zh 表"单独核对；其余（英文 + pads）走文本对照。
    phrases = [(p, e) for p, e in local_phrases(wake) if p not in cn_pinyin]

    problems = []

    # 1) 云端能下发的动作必须都是板侧认识的（否则设备只会回 unknown_action）。
    for action in sorted(cloud_actions - actions):
        problems.append(f"cloud sends action '{action}' that the board does not accept")

    # 2) 本地 MultiNet 口令（英文 + 拼音）编码的动作/颜色也必须在板侧存在。
    local_effects = set()
    for phrase, encoded in phrases + [(p, f"lighting:{op}") for p, op, _ in cn_pairs]:
        op = encoded.split(":", 1)[1]
        ns = encoded.split(":", 1)[0]
        if ns == "lighting" and op not in actions and op not in colours_board:
            problems.append(f"local phrase '{phrase}' encodes unknown action/colour '{op}'")
        if ns == "lighting" and op in actions:
            local_effects.add(op)

    # 3) 本地英文口令的措辞必须在云端英文表里同义存在。
    tables_norm = {lang: {action: {re.sub(r"\s+", "", item.lower()) for item in items}
                          for action, items in groups.items()}
                   for lang, groups in tables.items()}
    for phrase, encoded in phrases:
        op = encoded.split(":", 1)[1]
        if not encoded.startswith("lighting:") or op not in actions:
            continue
        compact = re.sub(r"\s+", "", phrase.lower())
        if compact not in tables_norm["en"].get(op, set()):
            problems.append(f"local phrase '{phrase}' is missing from the cloud en '{op}' word list")

    # 3b) 板侧中文（拼音）条目的汉字注释必须与云端中文表逐条对齐；
    #     颜色条目（op 是颜色名、不在 actions）对照云端 zh 的"X灯"直式短语形式。
    if len(cn_pairs) < 20:
        problems.append(f"local cn table parse found only {len(cn_pairs)} entries (expected 20)")
    for pinyin, op, hanzi in cn_pairs:
        if op in colours_cloud:
            if hanzi != colours_cloud[op] + "灯":
                problems.append(f"local cn colour '{pinyin}' ({hanzi}) differs from zh form '{colours_cloud[op]}灯'")
            continue
        if op not in actions:
            continue
        if hanzi not in tables_norm["zh"].get(op, set()):
            problems.append(f"local cn phrase '{pinyin}' ({hanzi}) is missing from the cloud zh '{op}' word list")

    # 4) 颜色词表必须一一对应。
    if set(colours_board) != set(colours_cloud):
        problems.append(f"colour names differ: board={sorted(colours_board)} cloud={sorted(colours_cloud)}")

    # 5) 云端每个动作（两种语言）都要有可用词形。
    for lang, groups in sorted(tables.items()):
        for action, items in sorted(groups.items()):
            if not items:
                problems.append(f"cloud {lang} action '{action}' has an empty word list")

    # 6) 语言隔离：英文表不得含 CJK，中文表不得含拉丁字母（防跨语言劫持回归）。
    for lang, groups in sorted(tables.items()):
        for action, items in sorted(groups.items()):
            for item in sorted(items):
                if lang == "en" and re.search(r"[一-鿿]", item):
                    problems.append(f"cloud en action '{action}' contains CJK phrase '{item}'")
                if lang == "zh" and re.search(r"[a-zA-Z]", item):
                    problems.append(f"cloud zh action '{action}' contains latin phrase '{item}'")

    # 7) 两种语言的动作集合必须一致（口令按语言成对维护）。
    if set(tables["en"]) != set(tables["zh"]):
        only_en = sorted(set(tables["en"]) - set(tables["zh"]))
        only_zh = sorted(set(tables["zh"]) - set(tables["en"]))
        problems.append(f"action sets differ between languages: only-en={only_en} only-zh={only_zh}")

    report = {
        "board_actions": sorted(actions),
        "local_phrases": len(phrases),
        "local_cn_pairs": len(cn_pairs),
        "local_effects": sorted(local_effects),
        "cloud_actions": sorted(cloud_actions),
        "cloud_phrases": {lang: sum(len(items) for items in groups.values())
                          for lang, groups in sorted(tables.items())},
        "colours": sorted(colours_board),
        "problems": problems,
    }
    if "--json" in sys.argv:
        print(json.dumps(report, ensure_ascii=False, indent=2))
    else:
        print(f"board actions : {', '.join(report['board_actions'])}")
        print(f"local phrases : en/pads={report['local_phrases']} cn(pinyin)={report['local_cn_pairs']} ({', '.join(report['local_effects'])})")
        print(f"cloud actions : {', '.join(report['cloud_actions'])}")
        phr = report["cloud_phrases"]
        print(f"cloud phrases : en={phr.get('en', 0)} zh={phr.get('zh', 0)} word forms; colours: {', '.join(report['colours'])}")
        if problems:
            print("\nINCONSISTENT:")
            for item in problems:
                print(f"  - {item}")
        else:
            print("\nOK: board / local / cloud (en+zh, language-isolated) lighting phrase tables agree")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
