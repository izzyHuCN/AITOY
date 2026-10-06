# -*- coding: utf-8 -*-
"""两处文档/注释的小修（都不进 .bin：一处是注释，一处是产品档表里的说明行）"""
import io

# 1) board .cc 注释错字：长 -> 长按
P1 = r"C:\AITOY\esp-spot\example\xiaozhi_wakeword_up\main\boards\esp-spot\esp_spot_board_push.cc"
s = open(P1, "rb").read().decode("utf-8")
old1 = "真人的 2 秒长照旧生效"
new1 = "真人的 2 秒长按照旧生效"
assert s.count(old1) == 1, s.count(old1)
open(P1, "wb").write(s.replace(old1, new1).encode("utf-8"))
print("cc comment typo fixed")

# 2) touch-profiles.txt：hold 说明里补上"必须同时 filter=on"
P2 = r"C:\AITOY\tools\touch-profiles.txt"
raw = open(P2, "rb").read()
t = raw.decode("utf-8")
assert t.count("\n") == t.count("\r\n")
lines = t.split("\r\n")
old_block = [
    "#                         ESP_SPOT_BGM_HOLD_MS，0 = 点一下就放 = on 的行为）。",
]
new_block = old_block + [
    "#                         **hold 必须同时 filter=on**（config.h 有 #error 守卫）：IO7",
    "#                         浮空时\"空闲 15 秒关功放\"的电源瞬变会把它顶起来、连续 active",
    "#                         ≥2 秒（2026-10-03 实测 7/7 次都在关功放后 2050~2060ms），",
    "#                         长按档靠第 1 层的电源切换时刻戳把这个假按下按\"按下时刻\"识别",
    "#                         出来（board 文件 OnBgmPress 那一套：OnBgmHoldPress），那个",
    "#                         时刻戳只在过滤开的档里存在。",
]
hits = [i for i in range(len(lines) - 1) if lines[i:i + 1] == old_block]
assert len(hits) == 1, len(hits)
i = hits[0]
lines[i:i + 1] = new_block
open(P2, "wb").write("\r\n".join(lines).encode("utf-8"))
print("touch-profiles.txt hold doc updated")
