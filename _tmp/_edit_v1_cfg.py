# -*- coding: utf-8 -*-
import io, sys
XZ = r"C:\AITOY\esp-spot\example\xiaozhi_wakeword_up"

def rd(p):
    return io.open(p, "r", encoding="utf-8", newline="").read()
def wr(p, t):
    io.open(p, "w", encoding="utf-8", newline="").write(t)

# ---------- 1) main/boards/esp-spot/config.h ----------
p = XZ + r"\main\boards\esp-spot\config.h"
t = rd(p)
orig = t

a = (" *     0.06 -> 60 (default, what every doll has used so far)\r\n"
     " *     0.035 -> 35 / 0.015 -> 15 / 0.008 -> 8  (the three calibration levels, see\r\n"
     " *             build-test-sens.bat and 触摸灵敏度调试.md)\r\n")
b = (" *     0.06 -> 60 (default, what every doll has used so far)\r\n"
     " *     0.050 -> 50 (2026-09-29: the FINE-TUNE level. The real machine showed\r\n"
     " *             0.035/0.020 were far too sensitive, so v1 moves ONE small step\r\n"
     " *             down from 0.06 instead of a half/thirds step)\r\n"
     " *     0.035 -> 35 / 0.015 -> 15 / 0.008 -> 8  (the three calibration levels, see\r\n"
     " *             build-test-sens.bat and 触摸灵敏度调试.md)\r\n")
assert t.count(a) == 1, "cfg doc anchor"
t = t.replace(a, b)

a = (" * A literal (0.008 / 0.015 / 0.02 / 0.035 / 0.06) so the .bin carries the value in plain\r\n"
     " * text and build-test-sens.bat / the batch burner can prove that the level they\r\n"
     " * wanted is really the level inside the file. A printf format string on its own\r\n"
     " * contains no number - the value would only appear at run time, on the wire.\r\n")
b = (" * A literal (0.008 / 0.015 / 0.02 / 0.035 / 0.05 / 0.06) so the .bin carries the value in\r\n"
     " * plain text and build-test-sens.bat / the batch burner can prove that the level they\r\n"
     " * wanted is really the level inside the file. A printf format string on its own\r\n"
     " * contains no number - the value would only appear at run time, on the wire.\r\n"
     " *\r\n"
     " * 0.050 with three decimals (not \"0.05\") on purpose: every grep in\r\n"
     " * build-test-sens.bat / tools\touch-levels.txt looks for the PREFIX\r\n"
     " * \"threshold=0.05\", which both spellings satisfy, and item 16's A1d parses the\r\n"
     " * number and compares it with a 0.001 tolerance - so the third decimal can never\r\n"
     " * be mistaken for another level. (The custom-threshold path built from an\r\n"
     " * arbitrary number does land on \"<unlisted>\" here and relies on the %.3f of the\r\n"
     " * same log line - that is why A1d compares NUMBERS and not this text.)\r\n")
assert t.count(a) == 1, "cfg literal-list anchor"
t = t.replace(a, b)

a = ("#elif DOLL_TOUCH_THRESHOLD_MILLI == 35\r\n"
     "#define DOLL_TOUCH_THRESHOLD_TEXT  \"0.035\"\r\n")
b = ("#elif DOLL_TOUCH_THRESHOLD_MILLI == 35\r\n"
     "#define DOLL_TOUCH_THRESHOLD_TEXT  \"0.035\"\r\n"
     "#elif DOLL_TOUCH_THRESHOLD_MILLI == 50\r\n"
     "#define DOLL_TOUCH_THRESHOLD_TEXT  \"0.050\"\r\n")
assert t.count(a) == 1, "cfg 35 branch anchor"
t = t.replace(a, b)

a = ("/* One line, printed at boot and greppable inside the .bin:\r\n"
     " *     touch sensitivity: threshold=0.035 (sens level 2)\r\n")
b = ("/* One line, printed at boot and greppable inside the .bin:\r\n"
     " *     touch sensitivity: threshold=0.050 (sens level 7)\r\n")
assert t.count(a) == 1, "cfg boot line anchor"
t = t.replace(a, b)

assert t != orig
wr(p, t)
print("[ok] config.h: 0.050 -> \"0.050\", sens level 7 doc")

# ---------- 2) simple_touch readout firmware candidate column ----------
p = r"C:\AITOY\esp-spot\example\simple_touch\main\main.c"
t = rd(p)
orig = t
a = "#define LEVEL_COUNT 5"
assert t.count(a) == 1, "LEVEL_COUNT"
t = t.replace(a, "#define LEVEL_COUNT 6")
a = "static const float kLevels[LEVEL_COUNT] = { 0.060f, 0.035f, 0.015f, 0.008f, 0.020f };\r\nstatic const char *kLevelNames[LEVEL_COUNT] = { \"L1=0.060\", \"L2=0.035\", \"L3=0.015\", \"L4=0.008\", \"L5=0.020\" };\r\n"
assert t.count(a) == 1, "kLevels"
b = ("static const float kLevels[LEVEL_COUNT] = { 0.060f, 0.050f, 0.035f, 0.015f, 0.008f, 0.020f };\r\n"
     "static const char *kLevelNames[LEVEL_COUNT] = { \"L1=0.060\", \"L2=0.050\", \"L3=0.035\", \"L4=0.015\", \"L5=0.008\", \"L6=0.020\" };\r\n")
t = t.replace(a, b)
assert t != orig
wr(p, t)
print("[ok] simple_touch main.c: kLevels[] 加了 0.050（L2），LEVEL_COUNT 5->6")
