# -*- coding: utf-8 -*-
"""每个产品档的"四个触点到底会说什么" —— 一张可核对的表。

    python C:\\AITOY\\tools\\show-touch-voices.py            # 全部产品档
    python C:\\AITOY\\tools\\show-touch-voices.py bear_r33   # 只看一款

真源：
  * 四触点映射 + 档位 + bgm/filter/led/sleep  ->  C:\\AITOY\\tools\\touch-profiles.txt
  * 每句话的文本                              ->  C:\\AITOY\\doll-voice\\<角色>\\<语言>\\lines.json
  * 片上实际会播哪几段                        ->  固件按映射取 <功能>_<序号>.ogg（轮播条数：
                                                 belly 4 / hand·foot·head·nose 2 / hat·neck 1 / off 0）
                                                                                 nose 的 2 = nose_1 + nose_long（长按）

它解决什么问题（2026-10-06 用户报"四个触摸点语音和体验卡不一样"）：
产品档映射只有该产品的固件里有；如果拿英文包配**通用**固件，四触点会退回生产映射
（IO3=nose / IO9=hat / IO13=belly / IO14=neck），听到的与表里写的就不是一回事。
本脚本按真源把"哪个引脚 -> 哪些片段 -> 每句文本"摊开，逐句可比对。

只读：不写任何文件、不碰固件与素材。退出码 0 = 全部产品档都能拼出完整可播清单；
1 = 有产品档引用了包里没有的片段（或 lines.json 缺文本）。
"""
import io
import json
import os
import sys

# 控制台/管道可能是 GBK（中文 Windows 默认）：西语的 ñ 这类字符编不进去，
# print 会抛 UnicodeEncodeError 把整份报告打断。宁可退化成 "?" 也不能崩
# （与 esp-spot 侧 build_default_assets.py 同一课，见 docs\STATUS.md 铁律 17）。
try:
    sys.stdout.reconfigure(errors="replace")
    sys.stderr.reconfigure(errors="replace")
except Exception:                                             # noqa: BLE001
    pass

ROOT = r"C:\AITOY"
PROFILES = os.path.join(ROOT, "tools", "touch-profiles.txt")
VOICES = os.path.join(ROOT, "doll-voice", "voices.json")
LANGS = ("zh", "en", "es")

# 与固件/生成器一致：功能 -> 轮播条数（config.h 的 DOLL_PAD_TABLE + 生成器 :pinmap）
CLIP_COUNT = {"belly": 4, "hand": 2, "foot": 2, "head": 2, "nose": 2, "hat": 1, "neck": 1, "off": 0}
# 生产映射（Kconfig 默认，0 = 该引脚默认）：通用固件就是这个
PRODUCTION = {"IO3": "nose", "IO9": "hat", "IO13": "belly", "IO14": "neck"}
PADS = ("IO3", "IO9", "IO13", "IO14")
ALL_FUNCS = ("hand", "foot", "belly", "head", "nose", "hat", "neck")


def read_profiles():
    rows = []
    with io.open(PROFILES, "r", encoding="utf-8") as fh:
        for raw in fh:
            line = raw.strip()
            if not line or line.startswith("#"):
                continue
            c = [x.strip() for x in line.split("|")]
            if len(c) < 8 or c[0] == "product_tag":
                continue
            rows.append({
                "tag": c[0], "role": c[1], "lang": c[2], "level": c[3],
                "pads": dict(zip(PADS, c[4:8])),
                "bgm": c[9] if len(c) > 9 and c[9] else "on",
                "filter": c[10] if len(c) > 10 and c[10] else "off",
                "led": c[11] if len(c) > 11 else "",
                "sleep": c[12] if len(c) > 12 else "",
                "remark": c[8] if len(c) > 8 else "",
            })
    return rows


def clips_for(fn):
    """功能 -> 该功能会播的片段名（按固件取法）"""
    if fn in ("off", "default", ""):
        return []
    if fn == "nose":
        return ["nose_1", "nose_long"]           # 短按 + 长按
    return ["%s_%d" % (fn, i) for i in range(1, CLIP_COUNT.get(fn, 0) + 1)]


def main():
    only = sys.argv[1] if len(sys.argv) > 1 else None
    rows = read_profiles()
    voices = json.loads(io.open(VOICES, "rb").read().decode("utf-8"))
    problems = []
    for r in rows:
        if only and r["tag"] != only:
            continue
        print("=" * 78)
        print("产品档 %s   角色 %s   表里语言 %s   档位 %s" % (r["tag"], r["role"], r["lang"], r["level"]))
        print("  音乐点(bgm)=%s  触摸过滤=%s  灯环=%s  深睡=%s" % (
            r["bgm"], r["filter"], r["led"] or "缺省(板载单颗)", r["sleep"] or "缺省"))
        print("  %s" % r["remark"])
        for lang in LANGS:
            if not voices.get(r["role"], {}).get(lang):
                problems.append("%s/%s：voices.json 里没有这个语言变体" % (r["tag"], lang))
                continue
            lp = os.path.join(ROOT, "doll-voice", r["role"], lang, "lines.json")
            texts = json.loads(io.open(lp, "rb").read().decode("utf-8")) if os.path.exists(lp) else {}
            print("  ---- %s ----" % lang)
            if not texts:
                problems.append("%s/%s：lines.json 不在" % (r["tag"], lang))
                continue
            for pad in PADS:
                fn = r["pads"][pad]
                if fn == "default":
                    print("    %-5s = default -> 生产映射(%s)" % (pad, PRODUCTION[pad]))
                    continue
                clips = clips_for(fn)
                if not clips:
                    print("    %-5s = off（这个脚不播东西）" % pad)
                    continue
                for c in clips:
                    t = texts.get(c)
                    if t is None:
                        problems.append("%s/%s：lines.json 里没有 %s 的文本" % (r["tag"], lang, c))
                        t = "<lines.json 缺这条>"
                    print("    %-5s %-10s %s" % (pad, c, t))
        used = {v for v in r["pads"].values() if v != "default"}
        unused = sorted(set(ALL_FUNCS) - used)
        print("  [本套不播的功能] %s —— 对应片段仍在资源包里（16 段全套），只是这四个脚不指向它们"
              % (", ".join(unused) if unused else "无（六个功能全用上了）"))
    print("=" * 78)
    if problems:
        print("发现 %d 个问题：" % len(problems))
        for p in problems:
            print("  [FAIL] %s" % p)
        return 1
    print("全部产品档的触点清单都能拼出来（映射取自 touch-profiles.txt，文本取自 lines.json）")
    return 0


if __name__ == "__main__":
    sys.exit(main())
