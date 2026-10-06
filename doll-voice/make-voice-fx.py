"""从 voices.json 派生云端配方 voice_fx.json（唯一真源 = voices.json）。

为什么要有这个脚本：`voices.json`（本地包）与 `xiaozhi-server/patches/voice_fx.json`（云端后期）
必须成对；以前靠手工同步，换引擎那次就差点漏。现在云端配方由本地矩阵**自动生成**：
  键  = (volc_voice, speech_rate)   —— 与云端 provider 的 (voice, speech_rate) 对齐
  pitch = rubberband 系数（本地用；云端由 provider 换算成火山原生 pitch 百分比）
  fx    = 回声串（云端用流式 FIR 复刻；本地用 ffmpeg aecho）

用法：
    python C:\\AITOY\\doll-voice\\make-voice-fx.py            # 写入
    python C:\\AITOY\\doll-voice\\make-voice-fx.py --check     # 只校验是否已一致（不写）
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

VOICES = Path(r"C:\AITOY\doll-voice\voices.json")
OUT = Path(r"C:\AITOY\xiaozhi-server\patches\voice_fx.json")

COMMENT = (
    "云端 TTS 后期配方（本文件由 doll-voice\\make-voice-fx.py 从 voices.json 自动派生，别手改）。"
    "键 = (火山音色 volc_voice, 火山语速 speech_rate)："
    "火山腿在 PCM 上做流式回声（复刻 ffmpeg aecho）+ 原生 pitch（tts_pitch 百分比 ↔ ±12 半音）；"
    "EdgeTTS 腿（回滚用）仍按 (edge voice, rate) 查同一份表。"
    "pitch 是本地 rubberband 系数（1.0 = 不变调），云端换算方式见 patches/aitoy_tts_fx.py。"
)


def collapse_equivalent(recipes: list, where: str) -> list:
    """同键且 pitch/fx 一致 => 等价，只留第一条；同键而 pitch 或 fx 不同 => 报冲突并退出。

    为什么"同键即等价"：云端两条腿查配方都是线性扫、**首个命中就用**
    （xiaozhi-server/patches/huoshan_double_stream_apikey.py、deploy/out/patches/edge_tts_postprocess.py），
    后一条永远轮不到 —— 所以同键 + pitch/fx 相同就是同一条配方，
    多出来的只是复用型 SKU「逐字段复制基线」的复制痕迹，不该当成错误。
    """
    seen = {}        # 键 -> 已收录的第一条配方
    seenFrom = {}    # 键 -> 第一条配方的 角色/语言（报冲突时指认用）
    uniq = []
    merged = []
    for r in recipes:
        if not isinstance(r, dict):
            continue
        key = (r.get("voice"), r.get("rate"))
        prev = seen.get(key)
        if prev is not None:
            samePitch = abs(float(prev.get("pitch", 1.0)) - float(r.get("pitch", 1.0))) <= 1e-9
            sameFx = (prev.get("fx") or "") == (r.get("fx") or "")
            if not (samePitch and sameFx):
                raise SystemExit(
                    "配方键冲突：{0} 同时属于 {1} 与 {2}/{3}，且参数不同"
                    "（pitch {4} vs {5}、fx {6} vs {7}）—— 云端按 (voice, rate) 首个命中即用，会二义".format(
                        key, seenFrom[key], r.get("role", "?"), r.get("lang", "?"),
                        prev.get("pitch"), r.get("pitch"),
                        repr(prev.get("fx") or ""), repr(r.get("fx") or "")))
            merged.append(key)
            continue
        seen[key] = r
        seenFrom[key] = "{0}/{1}".format(r.get("role", "?"), r.get("lang", "?"))
        uniq.append(r)
    if merged:
        print("[INFO] {0}：同键 {1} 条（{2} 组）参数一致（pitch/fx 相同），已合并为 1 条"
              "（云端首个命中即用，完全等价）".format(where, len(merged), len(set(merged))))
    return uniq


def build() -> dict:
    data = json.loads(VOICES.read_text(encoding="utf-8"))
    recipes = []
    for role, langs in data.items():
        if role.startswith("_"):
            continue
        for lang, cfg in langs.items():
            if lang.startswith("_"):
                continue
            engine = cfg.get("engine", "edge")
            voice = cfg.get("volc_voice") if engine == "volc" else cfg.get("voice")
            rate = cfg.get("speech_rate") if engine == "volc" else cfg.get("rate")
            pitch = float(cfg.get("pitch", 1.0))
            fx = cfg.get("fx", "") or ""
            # 现役腿（火山）
            recipes.append({
                "role": role,
                "lang": lang,
                "leg": "volc",
                "voice": voice,
                "rate": rate,
                "pitch": pitch,
                "fx": fx,
            })
            # 回滚腿（edge）：同一槽位补一条 edge 键，切回 edge 时配方照样命中，
            # 不用重新生成这个文件（否则变调/回声会静默丢失）
            if cfg.get("voice"):
                recipes.append({
                    "role": role,
                    "lang": lang,
                    "leg": "edge",
                    "voice": cfg["voice"],
                    "rate": int(cfg.get("rate", 0)),
                    "pitch": pitch,
                    "fx": fx,
                })
    # 键必须唯一**且参数一致**。云端两条腿查配方都是线性扫、首个命中即用
    # （xiaozhi-server\patches\huoshan_double_stream_apikey.py、deploy\out\patches\edge_tts_postprocess.py），
    # 所以 (voice, rate) 相同 + pitch/fx 也相同 = 两条配方完全等价，合并成一条即可
    # （复用型 SKU「逐字段复制基线」必然产生这种同键条目，那不是错误，不该让 --check 红灯）。
    # 只有同键而 pitch 或 fx 不同，才是真二义：仍然报冲突并退出（保住抓真二义的能力）。
    recipes = collapse_equivalent(recipes, "voices.json 派生")
    return {"_comment": COMMENT, "loudness": -18, "recipes": recipes}


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--check", action="store_true", help="只校验是否与 voices.json 一致")
    args = ap.parse_args()

    want = build()
    text = json.dumps(want, ensure_ascii=False, indent=2) + "\n"
    if args.check:
        have = OUT.read_text(encoding="utf-8") if OUT.exists() else ""
        # 再看现有文件自身有没有真二义（手改 / 合并冲突留下的痕迹）：
        # 同键且 pitch/fx 一致 = 等价（放过）；同键而参数不同 = 报冲突、非零退出。
        try:
            collapse_equivalent(list(json.loads(have or "{}").get("recipes", [])), "现有 voice_fx.json")
        except json.JSONDecodeError as exc:
            print("[不一致] {0} 不是合法 JSON：{1}".format(OUT, exc))
            return 1
        if have.strip() == text.strip():
            print("[OK] voice_fx.json 与 voices.json 一致（%d 条配方）" % len(want["recipes"]))
            return 0
        print("[不一致] voice_fx.json 需要重新生成：python make-voice-fx.py")
        return 1

    OUT.write_text(text, encoding="utf-8")
    fxed = [r for r in want["recipes"] if r["fx"]]
    pitched = [r for r in want["recipes"] if abs(r["pitch"] - 1.0) > 1e-9]
    print(f"[OK] 已写入 {OUT}（{len(want['recipes'])} 条配方：{len(pitched)} 条带变调，{len(fxed)} 条带回声）")
    for r in want["recipes"]:
        if r["fx"] or abs(r["pitch"] - 1.0) > 1e-9:
            print(f"    {r['role']}/{r['lang']:<3} voice={r['voice']:<44} rate={r['rate']:<4} pitch={r['pitch']:<5} fx={'有' if r['fx'] else '无'}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
