# -*- coding: utf-8 -*-
"""config.h: boot tag 加 milli=<整数>。纯日志文本（自定义阈值也能在 bin 里 grep 到）。"""
import io

P = r"C:\AITOY\esp-spot\example\xiaozhi_wakeword_up\main\boards\esp-spot\config.h"
NL = "\r\n"
BS = "\\"
t = io.open(P, "r", encoding="utf-8", newline="").read()
o = t

a = NL.join([
    '/* One line, printed at boot and greppable inside the .bin:',
    ' *     touch sensitivity: threshold=0.050 (sens level 7)',
    ' * The %d/%.3f values that follow it are the real numbers. */',
    '#define DOLL_TOUCH_SENS_TAG ' + BS,
    '    "touch sensitivity: threshold=" DOLL_TOUCH_THRESHOLD_TEXT ' + BS,
    '    " (sens level " DOLL_TOUCH_STR(DOLL_TOUCH_SENS_LEVEL) ")"',
    ''])
print("tag anchor count:", t.count(a))
assert t.count(a) == 1

b = NL.join([
    '/* One line, printed at boot and greppable inside the .bin:',
    ' *     touch sensitivity: threshold=0.050 milli=50 (sens level 7)',
    ' * The %d/%.3f values that follow it are the real numbers. */',
    '#define DOLL_TOUCH_SENS_TAG ' + BS,
    '    "touch sensitivity: threshold=" DOLL_TOUCH_THRESHOLD_TEXT ' + BS,
    '    " milli=" DOLL_TOUCH_STR(DOLL_TOUCH_THRESHOLD_MILLI) ' + BS,
    '    " (sens level " DOLL_TOUCH_STR(DOLL_TOUCH_SENS_LEVEL) ")"',
    ''])
t = t.replace(a, b)

a2 = ' * 0.050 with three decimals (not "0.05") on purpose: every grep in'
print("comment anchor count:", t.count(a2))
assert t.count(a2) == 1
b2 = NL.join([
    ' * milli=<integer> is a FIELD ADDED 2026-09-29 evening, on top of the text above,',
    ' * for the "custom threshold" path of test-menu item 15: there the user types any',
    ' * number (0.005..0.06), config.h has no literal for it, so the text above says',
    ' * "<unlisted>" - but milli= still carries the real integer (0.045 -> milli=45),',
    ' * which is what lets the build script prove that the value it was asked to build',
    ' * really sits inside the .bin. Purely additive log text: every existing check',
    ' * greps a prefix, and the four production sdkconfig files keep working',
    ' * (milli=60 via the fallback above).',
    ' *',
    ' * 0.050 with three decimals (not "0.05") on purpose: every grep in'])
t = t.replace(a2, b2)

assert t != o
io.open(P, "w", encoding="utf-8", newline="").write(t)
print("[ok] config.h tag 已加 milli=")
