# -*- coding: utf-8 -*-
"""sdkconfig.console-test-v1 = sdkconfig.console-test 的副本 + 两个配置块（与 v0/v2 同位置）。
   v1 = 2026-09-29 真机反馈后的「微调档」：触摸只降一小步（0.06 -> 0.05），摇晃只加一点去抖。"""
import io, shutil
XZ = r"C:\AITOY\esp-spot\example\xiaozhi_wakeword_up"
src = XZ + r"\sdkconfig.console-test"
dst = XZ + r"\sdkconfig.console-test-v1"

ls = io.open(src, "r", encoding="utf-8", newline="").read().split("\r\n")
assert ls[681] == "# Plush doll configuration", repr(ls[681])   # 0-based -> 第 682 行

BLOCK = [
 "#",
 "# Plush doll touch sensitivity",
 "#",
 "CONFIG_ESP_SPOT_TOUCH_THRESHOLD_MILLI=50",
 "CONFIG_ESP_SPOT_TOUCH_SENS_LEVEL=7",
 "CONFIG_ESP_SPOT_TOUCH_CHARGE_TIMES=234",
 "CONFIG_ESP_SPOT_TOUCH_SAMPLE_PERIOD_MS=11",
 "# end of Plush doll touch sensitivity",
 "",
 "#",
 "# Plush doll motion (shake) sensitivity",
 "#",
 "",
 "#",
 "# Defaults = the values the doll has always used. Lowering a threshold / raising",
 "#",
 "",
 "#",
 "# a cooldown makes shaking HARDER to trigger (2026-09-29: dolls were waking up",
 "#",
 "",
 "#",
 "# from being picked up). Read the help text before changing one.",
 "#",
 "# v1 (2026-09-29 evening, fine-tune): the v2 set was too dull on the real machine,",
 "# so every knob here moves ONE small step from the old values, not a factor of two:",
 "#   push 150->200 (not 300), hold 40->50 (not 80), gyro gate 60->55 (not 40),",
 "#   shake peak 1800->2000 (not 2500), board cooldown 1000->1500 (not 3000);",
 "#   shake_min_peaks / shake_cooldown keep the old 3 / 600.",
 "#",
 "CONFIG_ESP_SPOT_IMU_PUSH_COOLDOWN_MS=1500",
 "CONFIG_ESP_SPOT_PUSH_THRESHOLD_MG=200",
 "CONFIG_ESP_SPOT_PUSH_MIN_HOLD_MS=50",
 "CONFIG_ESP_SPOT_PUSH_GYRO_GATE_DPS=55",
 "CONFIG_ESP_SPOT_SHAKE_THRESHOLD_MG=2000",
 "CONFIG_ESP_SPOT_SHAKE_MIN_PEAKS=3",
 "CONFIG_ESP_SPOT_SHAKE_COOLDOWN_MS=600",
 "# end of Plush doll motion (shake) sensitivity",
 "",
 "#",
]
out = ls[:681] + BLOCK + ls[681:]
io.open(dst, "w", encoding="utf-8", newline="").write("\r\n".join(out))
print("[ok] 写出", dst, "行数", len(out))

# 自证：与 console-test 逐行 diff 只应是新增的块；与 v2 只差那几个数字
a = io.open(src, "r", encoding="utf-8", newline="").read().split("\r\n")
import difflib
d = [l for l in difflib.unified_diff(a, out, "console-test", "console-test-v1", lineterm="", n=1)]
print("--- 与 console-test 的差异（应为纯新增）---")
for l in d[:12]: print(l)
print("   新增行数:", sum(1 for l in d if l.startswith("+") and not l.startswith("+++")))
