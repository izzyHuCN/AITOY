# -*- coding: utf-8 -*-
"""tools\touch-levels.txt：加 v1 行（menuid 1），base 挪到 5，注释同步。UTF-8 无 BOM + CRLF。"""
import io
P = r"C:\AITOY\tools\touch-levels.txt"
CR = "\r\n"
def L(s): return s.replace("\n", CR)
t = io.open(P, "r", encoding="utf-8", newline="").read()
o = t
def rep(a, b):
    global t
    a, b = L(a), L(b)
    assert t.count(a) == 1, "anchor x%d: %r" % (t.count(a), a[:80])
    t = t.replace(a, b)

rep(r"""#    1) ESP-Spot测试菜单.bat   item 15: level chooser + writes _tmp\touch-level.txt
#                              item 14: prints the current level + the others
""",
r"""#    1) ESP-Spot测试菜单.bat   item 15: level chooser (Enter = the v1 fine-tune level;
#                              choice 4 = "custom threshold" typed by the user) +
#                              writes _tmp\touch-level.txt
#                              item 14: prints the current level + the others
""")

rep(r"""#    menuid          item-15 choice number
""",
r"""#    menuid          item-15 choice number (4 is reserved for "custom threshold"
#                    inside item 15 and must never be used here)
""")

rep(r"""#  The 2026-09-29 afternoon levels (real-machine feedback: blind through plush,
#  and shaking woke the doll too easily). v2 = the default of item 15, v2s = the
#  stronger one for comparison. Both also carry the shake/push desense
#  (motion_detect Kconfig: push 0.15g->0.30g, hold 40->80ms, gyro gate 60->40dps,
#  shake 1.8g->2.5g / 3->4 peaks / 600->1500ms, board wake cooldown 1s->3s).
""",
r"""#  The 2026-09-29 afternoon levels (real-machine feedback: blind through plush,
#  and shaking woke the doll too easily). v2 / v2s carry the shake/push desense
#  (motion_detect Kconfig: push 0.15g->0.30g, hold 40->80ms, gyro gate 60->40dps,
#  shake 1.8g->2.5g / 3->4 peaks / 600->1500ms, board wake cooldown 1s->3s).
#
#  The 2026-09-29 evening level (v1) is the CURRENT one and the default of item 15.
#  Real-machine feedback on v2/v2s: "that was far too much - the pads were too
#  twitchy and the shake was too dull". So v1 moves every knob ONE SMALL STEP
#  instead of a factor of two, and it also writes the two shake knobs it did NOT
#  move (peaks 3 / cooldown 600) into its sdkconfig, so that file tells the whole
#  story on its own:
#     touch 0.060 -> 0.050   (one step, not 0.035/0.020)
#     push  150mg -> 200mg   (not 300)       hold 40 -> 50ms      (not 80)
#     gyro  60 -> 55 dps     (not 40)        shake 1800 -> 2000mg (not 2500)
#     board wake cooldown 1000 -> 1500ms     (not 3000)
#     touch timing (charge 234 / scan 11ms) untouched = the baseline values
""")

rep(r"""1|base|0.060|0.06|0|build-test-v0|sdkconfig.console-test-v0|baseline 0.06 (same params as build-test, freshly built so the boot log carries the level)
""",
r"""1|v1|0.050|0.05|7|build-test-v1|sdkconfig.console-test-v1|FINE-TUNE (current run): 0.050 = one small step from 0.06 + mild shake desense, default of item 15
5|base|0.060|0.06|0|build-test-v0|sdkconfig.console-test-v0|baseline 0.06 (same params as build-test, freshly built so the boot log carries the level)
""")

rep(r"""2|v2|0.035|0.035|5|build-test-v2|sdkconfig.console-test-v2|MAIN: 0.035 + tighter timing + shake desense
""",
r"""2|v2|0.035|0.035|5|build-test-v2|sdkconfig.console-test-v2|PREVIOUS main: 0.035 + tighter timing + strong shake desense (real machine: too much)
""")

rep(r"""# levels 2/3/4 of build-test-sens.bat (the 2026-09-29 morning single-variable
# builds) are NOT in this table on purpose: they are kept for A/B comparison
# only and are not offered by item 15.""",
r"""# levels 2/3/4 of build-test-sens.bat (the 2026-09-29 morning single-variable
# builds) are NOT in this table on purpose: they are kept for A/B comparison
# only and are not offered by item 15.
#
# Why base is menuid 5 and not 1: v1 took number 1 (it is the level the user is
# asked to pick - "item 15 -> 1"), and item 15 reserves 4 for the custom
# threshold, so the pre-existing rows keep 2/3 and base moved to 5. The menu
# prints this table verbatim, so the numbers on screen come from here.
#
# What "threshold_text" is for: it is the literal grepped inside the .bin
# ("threshold=<this>"). v1's entry is 0.05 while config.h bakes "0.050" - that
# grep is a substring match, so both spellings hit - and item 16's A1d compares
# the parsed NUMBER with a 0.001 tolerance instead of comparing text (which is
# what makes the custom level, whose text is "<unlisted>", checkable at all).""")

assert t != o
io.open(P, "w", encoding="utf-8", newline="").write(t)
print("[ok] tools\touch-levels.txt 更新")
for ln in t.split("\r\n"):
    if ln.strip() and not ln.lstrip().startswith("#"):
        ln.encode("ascii"); print("   ASCII ok:", ln[:70])
