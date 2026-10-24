#!/usr/bin/env python3
# -*- coding: utf-8 -*-
r"""B3 服务端参数改动（dry-run 默认，--apply 才写）。

改 3 个全局参数 + 1 行 VAD 模型配置（计划 D3 / D6 / D12）：
  sys_params 302 close_connection_no_voice_time : 120 -> 20     （没人在说话就早点收工，省 token）
  sys_params 105 device_max_output_size         : 500 -> 0      （禁用每日累计限制；单次回复500由独立限流器实施）
  sys_params 311 enable_websocket_ping          : false -> true （长连接保活，减少"启动困难/重连"）
  ai_model_config(VAD_SileroVAD).config_json    : threshold 0.5 -> 0.4
                                                 min_silence_duration_ms 700 -> 400（语音停顿判定更快，回复更快）

用法：
    python xiaozhi-server\\b3-apply-server-params.py            # 只打印将要做的改动
    python xiaozhi-server\\b3-apply-server-params.py --apply    # 真写（先自动备份到 b3-db-before.json）

2026-10-07 从 _tmp\b3\ 迁到 xiaozhi-server\（_tmp 会在 B8 清理，回滚路径必须能长期活着）：
改前真值 + 4 条回滚 SQL 都在 xiaozhi-server\b3-db-before.json。
"""
import io
import json
import os
import subprocess
import sys
import time

DB = "xiaozhi-esp32-server-db"
USER = "root"
PW = "REDACTED"
SCHEMA = "xiaozhi_esp32_server"
BACKUP = r"C:\AITOY\xiaozhi-server\b3-db-before.json"

WANT_PARAMS = {
    "302": ("close_connection_no_voice_time", "60"),   # 2026-10-07 用户反馈首句慢：空闲收工 20 s -> 60 s（会话保持更久，下次唤醒不必重开会话）
    "105": ("device_max_output_size", "0"),      # 2026-10-08 修正：此参数是日累计额度，不能冒充单次500字
    "311": ("enable_websocket_ping", "true"),
}
WANT_VAD = {"threshold": 0.4, "min_silence_duration_ms": 400}


def sql(query: str) -> str:
    cmd = [
        "docker", "exec", DB, "mysql", f"-u{USER}", f"-p{PW}",
        "--default-character-set=utf8mb4", "-N", "-B", "-e", query, SCHEMA,
    ]
    r = subprocess.run(cmd, capture_output=True)
    if r.returncode != 0:
        raise SystemExit("[FAIL] mysql 失败：" + r.stderr.decode("utf-8", "replace"))
    return r.stdout.decode("utf-8")


def main() -> int:
    apply = "--apply" in sys.argv

    rows = [l.split("\t") for l in sql(
        "SELECT id, param_code, param_value FROM sys_params WHERE id IN (302,105,311);"
    ).strip().splitlines()]
    print("== 现在 ==")
    cur_params = {}
    for rid, code, val in rows:
        cur_params[rid] = (code, val)
        print(f"  sys_params {rid:>3} {code:<32} = {val!r}")

    vad = [l.split("\t") for l in sql(
        "SELECT id, model_code, config_json FROM ai_model_config WHERE id='VAD_SileroVAD';"
    ).strip().splitlines()]
    print("== VAD ==")
    for vid, code, cfg in vad:
        data = json.loads(cfg)
        print(f"  id={vid} {code}")
        for k in WANT_VAD:
            print(f"    {k:<26} = {data.get(k)!r}  -> {WANT_VAD[k]!r}")
        others = {k: v for k, v in data.items() if k not in WANT_VAD}
        print(f"    (其余 {len(others)} 个键保持：{list(others)})")

    print("\n== 将要做 ==")
    for rid, (code, val) in cur_params.items():
        want = WANT_PARAMS[rid][1]
        print(f"  {'UPDATE' if want != val else '不变  '} sys_params {rid} ({code}): {val!r} -> {want!r}")
    for vid, code, cfg in vad:
        print(f"  {'UPDATE' if any(json.loads(cfg).get(k) != v for k, v in WANT_VAD.items()) else '不变  '} ai_model_config {vid} ({code}) 两个键")

    if not apply:
        print("\n[DRY-RUN] 没写任何东西。确认无误后加 --apply。")
        return 0

    os.makedirs(os.path.dirname(BACKUP), exist_ok=True)
    # b3-db-before.json 装的是"改之前"的真值 + 4 条回滚 SQL：绝不能让第二次 --apply
    # 用现在的值把它覆盖掉（那等于把回滚路径烧了）。已存在就写带时间戳的兄弟文件。
    target = BACKUP
    if os.path.exists(BACKUP):
        target = BACKUP[:-5] + "-" + time.strftime("%Y%m%d-%H%M%S") + ".json"
        print(f"[备份] {BACKUP} 已存在（改动前的真值，保留不动）-> 本次写 {target}")
    io.open(target, "w", encoding="utf-8", newline="\n").write(
        json.dumps(
            {
                "sys_params": {rid: {"param_code": c, "param_value": v} for rid, (c, v) in cur_params.items()},
                "ai_model_config": [{"id": v, "model_code": c, "config_json": cfg} for v, c, cfg in vad],
            },
            ensure_ascii=False, indent=2,
        )
    )
    print(f"\n[备份] {target}")

    for rid, (code, want) in WANT_PARAMS.items():
        old = cur_params.get(rid, ("", ""))[1]
        if old == want:
            print(f"[跳过] sys_params {rid} 已是 {want!r}")
            continue
        sql(f"UPDATE sys_params SET param_value='{want}' WHERE id={rid};")
        print(f"[写] sys_params {rid} {code}: {old!r} -> {want!r}")

    for vid, code, cfg in vad:
        data = json.loads(cfg)
        if all(data.get(k) == v for k, v in WANT_VAD.items()):
            print(f"[跳过] ai_model_config {vid} 已符合")
            continue
        data.update(WANT_VAD)
        new_cfg = json.dumps(data, ensure_ascii=False)
        esc = new_cfg.replace("\\", "\\\\").replace("'", "''")
        vid_sql = vid.replace("'", "''")   # id 是 varchar(32)，必须带引号
        sql(f"UPDATE ai_model_config SET config_json='{esc}' WHERE id='{vid_sql}';")
        print(f"[写] ai_model_config {vid} {code} -> {{'threshold': 0.4, 'min_silence_duration_ms': 400, ...}}")

    print("\n== 回读 ==")
    for rid, (code, want) in WANT_PARAMS.items():
        got = sql(f"SELECT param_value FROM sys_params WHERE id={rid};").strip()
        print(f"  sys_params {rid} ({code}) = {got!r}  {'OK' if got == want else 'FAIL'}")
    for vid, code, cfg in vad:
        vid_sql = vid.replace("'", "''")
        got = json.loads(sql(f"SELECT config_json FROM ai_model_config WHERE id='{vid_sql}';").strip())
        ok = all(got.get(k) == v for k, v in WANT_VAD.items())
        print(f"  ai_model_config {vid} threshold={got.get('threshold')!r} min_silence={got.get('min_silence_duration_ms')!r}  {'OK' if ok else 'FAIL'}")
    return 0


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    raise SystemExit(main())
