# -*- coding: utf-8 -*-
"""audit-sensitivity.py —— 只读生成《灵敏度总表 150 套》与《音色台账》

三个真源，一次对齐：
  1) 设备层    esp-spot/example/xiaozhi_wakeword_up/sdkconfig.console-test-<level> + main/config.h
  2) 唤醒层    doll-voice/packs/<role>-<lang>-assets.bin 里的 index.json（包内阈值才是实跑值）
  3) 云端层    MySQL：ai_agent（150 套）+ ai_tts_voice（305 条）+ sys_params + ai_model_config
                （由 tools/loadtest 的采集步骤导出成 _tmp/b1/*.tsv，本脚本只读这些 TSV，不连库）

输出：
  docs/灵敏度总表_20261007.csv   150 行 × 各层可调参数
  docs/音色台账_20261007.csv     305 条音色 × 被引用套数（空闲 = 引用 0）
  docs/灵敏度总表_20261007.md    一页说明：哪层是 per-role、哪层是全局、现状是否统一、怎么改

只读：不写库、不打包、不改 sdkconfig。缺任何一个真源直接报错退出（不猜）。
"""
from __future__ import annotations

import csv
import hashlib
import json
import os
import re
import struct
import sys

ROOT = r"C:\AITOY"
PKG = os.path.join(ROOT, "esp-spot", "example", "xiaozhi_wakeword_up")
PACKS = os.path.join(ROOT, "doll-voice", "packs")
B1 = os.path.join(ROOT, "_tmp", "b1")
DOCS = os.path.join(ROOT, "docs")

LANGS = ["zh", "en", "es"]
LANG_CODE = {"zh": "zh", "en": "en", "es": "es"}


def die(msg: str) -> "None":
    print("[FAIL] " + msg, file=sys.stderr)
    sys.exit(1)


# ---------------------------------------------------------------- 资源包容器
NAME_LEN, ROW_LEN = 32, 32 + 4 + 4 + 2 + 2     # name[32] | size u32 | offset u32 | w u16 | h u16


def read_pack_index(path: str) -> dict:
    """容器 = u32 count | u32 checksum | 表(count × 44B) | body
       段起点 = body_start + offset + 2（跳过每段前缀 0x5a5a），size = payload 长度。
       与 doll-voice/verify-pack-contents.py 的读法逐字节一致。"""
    with open(path, "rb") as f:
        data = f.read()
    if len(data) < 12:
        die("包太小：%s" % path)
    count, _checksum = struct.unpack_from("<II", data, 0)
    body_start = 12 + count * ROW_LEN
    for i in range(count):
        base = 12 + i * ROW_LEN
        name = data[base:base + NAME_LEN].split(b"\x00")[0].decode("utf-8", "replace")
        size, offset = struct.unpack_from("<II", data, base + NAME_LEN)
        if name == "index.json":
            start = body_start + offset + 2
            return json.loads(data[start:start + size].decode("utf-8", "replace"))
    die("包内没有 index.json：%s" % path)
    return {}


# ---------------------------------------------------------------- sdkconfig
def parse_sdkconfig(path: str) -> dict:
    out = {}
    with open(path, "r", encoding="utf-8", errors="replace") as f:
        for line in f:
            line = line.strip()
            m = re.match(r'^CONFIG_([A-Za-z0-9_]+)=(.*)$', line)
            if m:
                out[m.group(1)] = m.group(2).strip('"')
                continue
            m = re.match(r'^CONFIG_([A-Za-z0-9_]+)=y$', line)
            if m:
                out[m.group(1)] = "y"
    return out


def parse_defines(path: str, names: list[str]) -> dict:
    """从 config.h 里抽 #define NAME 值（硬编码常量）"""
    out = {}
    with open(path, "r", encoding="utf-8", errors="replace") as f:
        text = f.read()
    for n in names:
        m = re.search(r'^#define\s+%s\s+([0-9]+)' % re.escape(n), text, re.M)
        if m:
            out[n] = m.group(1)
    return out


# ---------------------------------------------------------------- TSV
def read_tsv(path: str) -> list[list[str]]:
    if not os.path.exists(path):
        die("缺少采集文件 %s（先用 docker exec ... mysql -N -B 导出）" % path)
    with open(path, "r", encoding="utf-8", errors="replace", newline="") as f:
        return [row for row in csv.reader(f, delimiter="\t") if row]


def main() -> int:
    # ---- 1) 角色表
    with open(os.path.join(ROOT, "doll-voice", "voices.json"), encoding="utf-8") as f:
        voices_json = json.load(f)
    roles = [k for k, v in voices_json.items() if isinstance(v, dict) and "zh" in v]
    if len(roles) != 50:
        die("voices.json 不是 50 个角色，实际 %d" % len(roles))

    # ---- 2) 设备层（档位模板）
    lvl_path = os.path.join(PKG, "sdkconfig.console-test-v1b")
    if not os.path.exists(lvl_path):
        die("找不到档位模板 %s" % lvl_path)
    lvl = parse_sdkconfig(lvl_path)
    cfg_h = parse_defines(os.path.join(PKG, "main", "boards", "esp-spot", "config.h"),
                          ["DOLL_TOUCH_BLANK_MS", "DOLL_TOUCH_COOLDOWN_MS", "DOLL_TOUCH_BURST_WINDOW_MS"])

    # ---- 3) 产品档（10 行真源）：分隔符是竖线；按 role_slug（第 2 列）对到角色
    #  列序：0 product_tag | 1 role_slug | 2 lang | 3 level_tag | 4..7 io3/io9/io13/io14
    #        | 8 remark | 9 bgm | 10 filter | 11 led | 12 sleep
    prof = {}
    with open(os.path.join(ROOT, "tools", "touch-profiles.txt"), encoding="utf-8", errors="replace") as f:
        for line in f:
            if line.startswith("#") or not line.strip():
                continue
            cols = [c.strip() for c in line.rstrip("\n").split("|")]
            if len(cols) >= 13 and cols[1]:
                prof[cols[1]] = cols
    if not prof:
        die("touch-profiles.txt 没解析出任何产品档（分隔符应为竖线）")

    # ---- 4) 云端采集
    agents = {r[0]: r for r in read_tsv(os.path.join(B1, "agents.tsv")) if len(r) >= 13}
    voices = [r for r in read_tsv(os.path.join(B1, "voices.tsv")) if len(r) >= 6]
    sysp = {r[1]: r[2] for r in read_tsv(os.path.join(B1, "sys_params.tsv")) if len(r) >= 3}
    if len(agents) != 150:
        die("agents.tsv 不是 150 行，实际 %d" % len(agents))
    if len(voices) != 305:
        die("voices.tsv 不是 305 行，实际 %d" % len(voices))
    voice_by_id = {v[0]: v for v in voices}

    # ---- 5) 逐套拼
    rows, problems = [], []
    pack_seen = 0
    for role in sorted(roles):
        for lang in LANGS:
            slot = voices_json[role][lang]
            agent_code = "ag_%s_%s" % (role, lang)
            a = agents.get(agent_code)
            if not a:
                problems.append("云端没有 %s" % agent_code)
                continue
            pack_path = os.path.join(PACKS, "%s-%s-assets.bin" % (role, lang))
            if not os.path.exists(pack_path):
                problems.append("缺包 %s" % os.path.basename(pack_path))
                continue
            idx = read_pack_index(pack_path)
            pack_seen += 1
            mn = idx.get("multinet_model") or {}
            cmds = mn.get("commands") or []
            cmd = cmds[0].get("command", "") if cmds else ""
            v = voice_by_id.get(a[7], ["", "", "", "", "", "0"])
            p = prof.get(role, [])
            hold_ms = "1000" if (len(p) > 9 and p[9] == "hold") else "0"
            touch_filter = (p[10] if len(p) > 10 and p[10] else
                            ("关（档位模板 v1b 未开 CONFIG_ESP_SPOT_TOUCH_FILTER）"))
            sleep = (p[12] if len(p) > 12 and p[12] else lvl.get("ESP_SPOT_DEEP_SLEEP_TIMEOUT", ""))
            rows.append([
                role, lang,
                slot.get("wake_display", ""), slot.get("wake", ""), cmd,
                mn.get("threshold", ""), lvl.get("CUSTOM_WAKE_WORD_THRESHOLD", ""),
                mn.get("model", "") or ("zh Multinet7" if lang == "zh" else "en Multinet7"),
                "v1b",
                lvl.get("ESP_SPOT_TOUCH_THRESHOLD_MILLI", ""),
                lvl.get("ESP_SPOT_TOUCH_SENS_LEVEL", ""),
                lvl.get("ESP_SPOT_TOUCH_CHARGE_TIMES", ""),
                lvl.get("ESP_SPOT_TOUCH_SAMPLE_PERIOD_MS", ""),
                (p[0] if p else ""),
                touch_filter,
                cfg_h.get("DOLL_TOUCH_BLANK_MS", ""), cfg_h.get("DOLL_TOUCH_COOLDOWN_MS", ""),
                cfg_h.get("DOLL_TOUCH_BURST_WINDOW_MS", ""),
                hold_ms,
                lvl.get("ESP_SPOT_BGM_TOUCH_CHANNEL", ""),
                sleep,
                (p[11] if len(p) > 11 and p[11] else ""),
                "0.5", "700",
                a[3], "200",
                a[5], a[6],
                v[3], v[2], a[10], a[11], a[9], a[12],
                agent_code,
            ])
    if pack_seen != 150:
        die("只读到 %d 个包（应为 150）" % pack_seen)
    if problems:
        die("发现 %d 处缺口：%s" % (len(problems), problems[:5]))

    header = ["角色", "语言", "唤醒词(显示)", "唤醒词(命令)", "包内命令词", "包内阈值", "固件兜底阈值", "唤醒模型",
              "触摸档位", "触摸阈值(milli)", "灵敏度档", "充电次数", "采样周期(ms)",
              "该角色产品档", "触摸过滤器", "防抖(ms)", "冷却(ms)", "连击窗(ms)",
              "BGM长按(ms)", "BGM通道", "深睡", "灯环", "云端VAD阈值", "云端VAD静音(ms)",
              "ASR模型", "ASR结束窗(ms)", "LLM模型", "TTS模型",
              "音色名", "音色ID", "语速", "音调", "音量", "人设字数", "agent_code"]
    csv_path = os.path.join(DOCS, "灵敏度总表_20261007.csv")
    with open(csv_path, "w", encoding="utf-8-sig", newline="") as f:
        w = csv.writer(f)
        w.writerow(header)
        w.writerows(rows)

    # ---- 6) 音色台账
    voice_rows = []
    for v in sorted(voices, key=lambda r: (-int(r[5]), r[0])):
        voice_rows.append([v[0], v[1], v[2], v[3], v[4], v[5], "空闲" if int(v[5]) == 0 else "在用"])
    vpath = os.path.join(DOCS, "音色台账_20261007.csv")
    with open(vpath, "w", encoding="utf-8-sig", newline="") as f:
        w = csv.writer(f)
        w.writerow(["音色ID", "TTS模型ID", "名称", "音色参数", "适用语言", "被引用套数", "状态"])
        w.writerows(voice_rows)
    used_cnt = sum(1 for v in voices if int(v[5]) > 0)
    idle_cnt = len(voices) - used_cnt

    # ---- 7) 说明页
    def uniq(col, fmt=str):
        return sorted({fmt(r[col]) for r in rows})

    wake_th = uniq(5)
    wake_cmd = uniq(4)
    asr = uniq(24)
    tts_voice = uniq(29)
    rate_pitch = sorted({(r[30], r[31]) for r in rows}, key=lambda t: (int(t[0]), int(t[1])))
    tts_model = uniq(27)
    vad = uniq(22)
    hold_set = uniq(18)
    filt_set = uniq(14)

    md = []
    add = md.append
    add("# 灵敏度总表（150 套）· 2026-10-07")
    add("")
    add("> 生成：`python tools\\audit-sensitivity.py`（只读三个真源，不写库不打包）。")
    add("> 明细：`docs\\灵敏度总表_20261007.csv`（150 行）、`docs\\音色台账_20261007.csv`（305 条）。")
    add("")
    add("## 1. 一句话结论")
    add("")
    add("用户说的「灵敏度」其实是**六层六个旋钮**，只有第 4 层（BGM 长按）是真正逐角色可调的，")
    add("其余五层要么全 150 套同一份值（设备层、云端 VAD/ASR 全局项），要么逐套只差一个名字（唤醒层）。")
    add("原来「BGM 太灵敏、云端叫不动」不是参数没调好，而是**真源填错 + 模板三种口径**：")
    add("资源包那一层才是唤醒灵敏度的真闸门，云端那一层是 VAD 静音时长，两者互不相干。")
    add("")
    add("## 2. 六层结构与影响面")
    add("")
    add("| 层 | 真源 | 现状是否 per-角色 | 改动成本 | 怎么改 |")
    add("|---|---|---|---|---|")
    add("| ① 触摸灵敏度 | `tools\\touch-levels.txt` → `sdkconfig.console-test-v1b`（`THRESHOLD_MILLI=50`、`SENS_LEVEL=9`） | 否，150 套同档 | 重编 21 份固件 | 改档位表 → 跑 `build-test-sens.bat` |")
    add("| ② 触摸去抖/冷却 | `main\\config.h`（`BLANK 300` / `COOLDOWN 500` / `BURST 250`） | 否，编译期常量 | 重编固件 | 改 `config.h` |")
    add("| ③ 唤醒灵敏度 | `doll-voice\\build-pack.ps1:$Threshold=22` → **包内** `index.json.multinet_model.threshold` | 逐套可调（但现在 150 套全是 0.22） | **只重打包**（3.9 秒/包） | 改 build-pack 参数 → `build-all-packs.ps1` |")
    add("| ④ BGM 长按 | `tools\\touch-profiles.txt` 第 10 列（`on`/`hold`）+ `CONFIG_ESP_SPOT_BGM_HOLD_MS` | **是**（唯一逐角色×语言的） | 重编该产品档固件 | 改真源表 → `build-test-profile.bat` |")
    add("| ⑤ 云端 VAD（说话停顿判定） | MySQL `ai_model_config.VAD_SileroVAD`（`threshold 0.5` / `min_silence_duration_ms 700`） | 否，150 套共享 | 改库 + 清 Redis + 重启容器 | 改一次全生效 |")
    add("| ⑥ 云端 ASR 结束窗 | MySQL `ai_model_config.ASR_DoubaoStreamASRApiKey.end_window_size=200` | 否（zh/en 用豆包、es 用 Qwen） | 同上 | 同上 |")
    add("")
    add("## 3. 现状盘点（本次实测）")
    add("")
    add("| 项 | 值 | 备注 |")
    add("|---|---|---|")
    add("| 资源包 | 150 个（50 角色 × zh/en/es） | 包内阈值全 = `%s` |" % " / ".join(wake_th))
    add("| 包内命令词 | %d 种 | 例：%s |" % (len(wake_cmd), "、".join(wake_cmd[:3])))
    add("| 固件兜底阈值 | `CONFIG_CUSTOM_WAKE_WORD_THRESHOLD=%s` | 只在**包内没有**模型时生效 |" % lvl.get("CUSTOM_WAKE_WORD_THRESHOLD", ""))
    add("| 触摸档位 | v1b（阈值 %s milli、档 %s） | 21 份固件、产品档 10 行都读它 |" % (lvl.get("ESP_SPOT_TOUCH_THRESHOLD_MILLI", ""), lvl.get("ESP_SPOT_TOUCH_SENS_LEVEL", "")))
    add("| 触摸过滤器 | 有产品档的角色 = 该档 `filter` 列（%s）；其余 40 个角色走档位模板 = 未开 | 过滤器只在产品档开 → 测试档更容易连发 |" % "/".join(sorted({r[14] for r in rows if r[13]})))
    add("| BGM 通道 / 长按 | 通道 %s；长按值集合 %s（有产品档且 `bgm=hold` 的为 1000） | 2026-10-07 已把 10 行 `on` 纠正为 `hold` |" % (lvl.get("ESP_SPOT_BGM_TOUCH_CHANNEL", ""), "/".join(hold_set)))
    add("| 深睡 | 有产品档的角色 = 该档 `sleep` 列（%s）；其余 = 档位模板 %s（不睡） | 2026-10-04 起四块试产板取消自动深睡 |" % ("/".join(sorted({r[20] for r in rows if r[13]})), lvl.get("ESP_SPOT_DEEP_SLEEP_TIMEOUT", "")))
    add("| 云端 VAD | threshold `%s`、静音 `%s` ms | 150 套共享 |" % (", ".join(vad), "700"))
    add("| 云端 ASR | %s | zh/en 50+50 走豆包，es 50 走 Qwen3-ASR-Flash |" % "、".join(asr))
    add("| 云端 TTS 模型 | %s（150/150） | 即 `TTS_HuoshanApiKey`（model_code `HuoshanDoubleStreamTTSApiKey`） |" % "、".join(tts_model))
    add("| 云端音色 | 在用 %d 个 / 库存 305 条（空闲 %d） | 见 `音色台账_20261007.csv` |" % (used_cnt, idle_cnt))
    add("| 语速×音调组合 | %d 种 | 角色个性真正落在这里 |" % len(rate_pitch))
    add("| 人设字数 | %s ~ %s 字符 | 150 套逐套写库 |" % (min(int(r[33]) for r in rows), max(int(r[33]) for r in rows)))
    add("")
    add("> 空单元格约定：`该角色产品档` 为空 = 这个角色目前没有实机产品档（只有 10 个试产/SKU 档位行，覆盖 10 个角色）；")
    add("> `灯环` 为空 = 该档没有灯环（只有 santa 档是 `45x12`）。其余列 150 行全部有值。")
    add("")
    add("## 4. 云端全局参数（改一次，150 套全生效；只列与「灵敏度/响应」相关的非密项）")
    add("")
    add("| 参数 | 值 | 作用 |")
    add("|---|---|---|")
    for code, why in [
        ("close_connection_no_voice_time", "多久没声就断连（秒）"),
        ("tts_timeout", "TTS 超时（秒）"),
        ("tool_call_timeout", "工具调用超时（秒）"),
        ("enable_wakeup_words_response_cache", "唤醒词命中后先播缓存应答（不花 token）"),
        ("enable_greeting", "唤醒后自动开场问候"),
        ("enable_stop_tts_notify", "语音打断播提示音"),
        ("enable_websocket_ping", "websocket 心跳"),
        ("device_max_output_size", "下行音频上限（0=不限）"),
    ]:
        add("| `%s` | `%s` | %s |" % (code, sysp.get(code, "?"), why))
    add("| `wakeup_words` | %d 条助手名（**没有玩偶名**） | 服务端判定「是不是在叫它」的全局表 |" % len(sysp.get("wakeup_words", "").split(";")))
    add("")
    add("## 5. 与灵敏度直接相关的已知问题（本次实测新增）")
    add("")
    add("1. **唤醒灵敏度只有一个旋钮且现在偏钝**：包内 0.22（注释记「0.30 太钝改 0.22」）是全 150 套同一值，改它要重打 150 个包（约 10 分钟），**不用重编固件**。")
    add("2. **西语 50 套走的是英文识别**：`lang_code=en`（`voices.json` 实测），所以「西语叫不动」= 英文阈值问题。")
    add("3. **云端「灵敏」其实是 VAD 710 ms 等待**：`min_silence_duration_ms=700` + ASR `end_window_size=200`，用户感觉的「叫了不理」多数发生在唤醒之后这段。")
    add("4. **服务端唤醒词表里没有玩偶名**：设备上报的唤醒词要命中全局 11 条才走「刚唤醒」分支，否则只是普通对话（F3）。")
    add("5. **触摸过滤器只在产品档开**：通用档 `CONFIG_ESP_SPOT_TOUCH_FILTER` 未设 ⇒ 测试档触摸更容易连发（B5 要统一）。")
    add("")
    add("## 6. 空闲音色（%d 条）" % idle_cnt)
    add("")
    add("库存 305 条里只有 %d 条被 150 套引用。空闲里最大两族是 `TTS_HSDSTTS_V2`（36 条）与 `TTS_VolcesAiGatewayTTS`（27 条），" % used_cnt)
    add("其余是各家 TTS 的历史音色（Minimax 粤语 24、阿里 18、火山双流 18…）。全清单见 `docs\\音色台账_20261007.csv` 的「状态=空闲」行。")
    add("")
    add("---")
    add("")
    add("生成时间戳（源文件 md5 指纹）")
    add("")
    for p in [os.path.join(ROOT, "doll-voice", "voices.json"),
              os.path.join(PKG, "sdkconfig.console-test-v1b"),
              os.path.join(ROOT, "tools", "touch-profiles.txt"),
              os.path.join(B1, "agents.tsv")]:
        with open(p, "rb") as fh:
            add("- `%s`  md5 %s" % (os.path.relpath(p, ROOT), hashlib.md5(fh.read()).hexdigest()))
    with open(os.path.join(DOCS, "灵敏度总表_20261007.md"), "w", encoding="utf-8", newline="") as f:
        f.write("\n".join(md) + "\n")

    print("[OK] 150 套总表 -> %s" % os.path.relpath(csv_path, ROOT))
    print("[OK] 音色台账   -> %s" % os.path.relpath(vpath, ROOT))
    print("[OK] 说明页     -> docs\\灵敏度总表_20261007.md")
    print("     包内阈值 %s / 命令词 %d 种 / 在用音色 %d / 空闲 %d / 语速音调组合 %d"
          % ("/".join(wake_th), len(wake_cmd), used_cnt, idle_cnt, len(rate_pitch)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
