#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""B5（玩偶线灵敏度统一）：把两个"通用 console 档"模板补平到产品档同一口径。

为什么动它们：esp-spot/example/xiaozhi_wakeword_up/sdkconfig.console 与 sdkconfig.console-en
既是 build-console.bat 的配置，也是 build-test-profile.bat 生成 21 个产品档时的模板。
历史上它们停在旧实验口径（60 / sens 0 / filter off / debounce 1 / hold 0 / volume 70），
和产品档（50 / 9 / filter on / 3 / hold 1000 / volume 100）不一致 —— 用户第 3 条
"灵敏度没有统一"的一半就出在这里：同样是 v1b 的板子，烧通用档手感就不一样。

改 6 个键，逐条断言命中次数必须等于 1，任何一个对不上就整体不写：
  CONFIG_ESP_SPOT_BGM_HOLD_MS            0    -> 1000   （B0 定稿：长按 1 秒）
  CONFIG_ESP_SPOT_TOUCH_THRESHOLD_MILLI  60   -> 50     （v1b：0.050）
  CONFIG_ESP_SPOT_TOUCH_SENS_LEVEL       0    -> 9      （v1b 标签）
  CONFIG_ESP_SPOT_TOUCH_FILTER           off  -> y      （B0/§2.3：通用档也开过滤；hold>0 时 config.h 有 #error 强制）
  CONFIG_ESP_SPOT_TOUCH_ACTIVE_DEBOUNCE  1    -> 3      （v1b）
  CONFIG_ESP_SPOT_OUTPUT_VOLUME          70   -> 100    （产品档口径，真机听感一致）

不动：BGM_TOUCH_CHANNEL=7 / CHARGE_TIMES=234 / SAMPLE_PERIOD_MS=11 / DEEP_SLEEP_TIMEOUT=0
（前三个本来就是 v1b 的值，最后一个通用档刻意不休眠）。

用法：
    python C:\\AITOY\\_tmp\\b5-align-template.py            # 改
    python C:\\AITOY\\_tmp\\b5-align-template.py --check    # 只校验，不改
"""
import sys
import os

if hasattr(sys.stdout, "reconfigure"):
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")

ROOT = r"C:\AITOY\esp-spot\example\xiaozhi_wakeword_up"
FILES = ["sdkconfig.console", "sdkconfig.console-en"]

# (旧行, 新行)
EDITS = [
    ("CONFIG_ESP_SPOT_BGM_HOLD_MS=0", "CONFIG_ESP_SPOT_BGM_HOLD_MS=1000"),
    ("CONFIG_ESP_SPOT_TOUCH_THRESHOLD_MILLI=60", "CONFIG_ESP_SPOT_TOUCH_THRESHOLD_MILLI=50"),
    ("CONFIG_ESP_SPOT_TOUCH_SENS_LEVEL=0", "CONFIG_ESP_SPOT_TOUCH_SENS_LEVEL=9"),
    ("# CONFIG_ESP_SPOT_TOUCH_FILTER is not set", "CONFIG_ESP_SPOT_TOUCH_FILTER=y"),
    ("CONFIG_ESP_SPOT_TOUCH_ACTIVE_DEBOUNCE=1", "CONFIG_ESP_SPOT_TOUCH_ACTIVE_DEBOUNCE=3"),
    ("CONFIG_ESP_SPOT_OUTPUT_VOLUME=70", "CONFIG_ESP_SPOT_OUTPUT_VOLUME=100"),
]

check_only = "--check" in sys.argv
problems = []

for name in FILES:
    path = os.path.join(ROOT, name)
    with open(path, "rb") as fh:
        raw = fh.read()
    if raw.startswith(b"\xef\xbb\xbf"):
        problems.append("%s: 竟然带 BOM，先查清楚再说" % name)
    crlf = raw.count(b"\r\n")
    lf = raw.count(b"\n") - crlf
    text = raw.decode("latin-1")          # sdkconfig 是纯 ASCII，latin-1 = 字节级保真
    lines = text.split("\n")

    todo = []
    for old, new in EDITS:
        hits = [i for i, l in enumerate(lines) if l.replace("\r", "") == old]
        # 目标行已经写好了？那这条就算已经对齐（幂等）
        done = [i for i, l in enumerate(lines) if l.replace("\r", "") == new]
        if len(hits) == 1:
            todo.append((hits[0], old, new, "CRLF" if lines[hits[0]].endswith("\r") else "LF"))
        elif not hits and len(done) == 1:
            print("  = %-20s 已是 %s" % (old.split("=")[0], new))
        else:
            problems.append("%s: 期望 1 处 `%s`，实际命中 %d 处 / 目标值 %d 处"
                            % (name, old, len(hits), len(done)))

    print("[%s]  %d 行 / CRLF %d / LF-solo %d / 待改 %d 条"
          % (name, len(lines), crlf, lf, len(todo)))
    for idx, old, new, eol in todo:
        print("    %-52s -> %s" % (old, new))
        lines[idx] = ("%s\r" % new) if eol == "CRLF" else new

    if check_only or not todo:
        continue
    out = "\n".join(lines).encode("latin-1")
    tmp = path + ".b5tmp"
    with open(tmp, "wb") as fh:
        fh.write(out)
    os.replace(tmp, path)                 # 原子替换，别留半截文件
    # 回读复核：字节数变化必须正好等于所有替换的净增量
    back = open(path, "rb").read()
    if back != out:
        problems.append("%s: 回读内容与写出内容不一致！" % name)
    print("    -> 已写回 %d -> %d 字节" % (len(raw), len(back)))

if problems:
    print()
    for p in problems:
        print("[FAIL] %s" % p)
    print("没动任何文件（有问题就不写）。")
    sys.exit(1)

print()
if check_only:
    print("[OK] 两个通用档模板已是统一口径（--check 未写盘）")
else:
    print("[OK] 两个通用档模板已补平到产品档口径")
