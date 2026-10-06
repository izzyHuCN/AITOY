# -*- coding: utf-8 -*-
# Add the v1b (final) row + narrative to tools\touch-levels.txt (UTF-8 no BOM, CRLF).
import sys

p = r'C:\AITOY\tools\touch-levels.txt'
t = open(p, 'rb').read().decode('utf-8')


def J(s):
    return s.replace('\n', '\r\n')


pairs = []

# ---- narrative: v1 was the evening default, v1b is the late-night final ----
pairs.append((
"""#  The 2026-09-29 evening level (v1) is the CURRENT one and the default of item 15.
#  Real-machine feedback on v2/v2s: "that was far too much - the pads were too
#  twitchy and the shake was too dull". So v1 moves every knob ONE SMALL STEP
#  instead of a factor of two, and it also writes the two shake knobs it did NOT
#  move (peaks 3 / cooldown 600) into its sdkconfig, so that file tells the whole
#  story on its own:""",
"""#  LEVEL v1b (2026-09-29 late night) IS THE FINAL ONE and the default of item 15:
#  the user took it to the real machine and settled the matter in three sentences -
#      touch  : v1's 0.050 is "just right"      -> unchanged (still 0.050/milli 50)
#      shake  : v1 was "too dull again", it has to be "only a little lower than
#               the original" -> every shake knob sits BETWEEN the stock value and
#               v1's, and only a little above stock:
#                   push_threshold_mg     150 -> v1 200 -> **180**
#                   push_min_hold_ms       40 -> v1  50 -> ** 45**
#                   push_gyro_gate_dps     60 -> v1  55 -> ** 58**
#                   shake_threshold_mg   1800 -> v1 2000 -> **1900**
#                   shake_min_peaks         3 -> v1   3 -> **  3** (not moved)
#                   shake_cooldown_ms     600 -> v1 600 -> **700**
#                   imu_push_cooldown_ms 1000 -> v1 1500 -> **1200**
#      volume : "turn it all the way up" -> layer 1 (the 0-100 playback level)
#               pinned to 100 (see the volume block below)
#  It is v1's touch threshold to the digit, so - exactly like loud - it needs its
#  own sens level to be tellable apart on the wire: v1b = 9 (v1 = 7, loud = 1).
#
#  The 2026-09-29 evening level (v1, menuid 1) is KEPT as the previous one for A/B.
#  Real-machine feedback on v2/v2s: "that was far too much - the pads were too
#  twitchy and the shake was too dull". So v1 moved every knob ONE SMALL STEP
#  instead of a factor of two, and it also wrote the two shake knobs it did NOT
#  move (peaks 3 / cooldown 600) into its sdkconfig, so that file tells the whole
#  story on its own:"""))

# ---- narrative: how the volume per level is kept honest ----
pairs.append((
"""# Why "loud" (2026-09-29, menu id 6): the user asked whether every volume knob was
# already at maximum. It was not - the 0-100 playback level (the "volume" the server
# sees, NVS audio/output_volume) defaulted to 70. This level is v1 with that one
# number changed (Kconfig ESP_SPOT_OUTPUT_VOLUME=100 + _PIN=y, i.e. it also wins over
# an old 70 already stored on the device). Touch/shake/timing/mapping are v1's, byte
# for byte, so the two builds differ in exactly one variable.""",
"""# Why "loud" (2026-09-29, menu id 6): the user asked whether every volume knob was
# already at maximum. It was not - the 0-100 playback level (the "volume" the server
# sees, NVS audio/output_volume) defaulted to 70. This level is v1 with that one
# number changed (Kconfig ESP_SPOT_OUTPUT_VOLUME=100 + _PIN=y, i.e. it also wins over
# an old 70 already stored on the device). Touch/shake/timing/mapping are v1's, byte
# for byte, so the two builds differ in exactly one variable. It stays for A/B; v1b
# (menuid 7) is the same "volume 100" on top of the FINAL shake set instead of v1's.
#
#  THE PLAYBACK VOLUME PER LEVEL lives in exactly two places, and they must agree:
#     build-test-sens.bat          set VOLUME= / set VOLPIN= inside the level block
#     <that level's> sdkconfig     CONFIG_ESP_SPOT_OUTPUT_VOLUME= / _PIN=y
#  (no symbol in the sdkconfig = config.h falls back to 70 / pin 0 = the production
#  value, which is what every level except v1b and loud does).
#  tools\\check-touch-levels.ps1 cross-checks those two for every row below, so a level
#  cannot silently claim "volume maxed" while building at 70. The menu's item 15 reads
#  the volume OUT OF THE SDKCONFIG (the file that really gets compiled) and writes it
#  into _tmp\\touch-level.txt; item 16 copies that plus the boot log's own
#  "audio volume:" line into the acceptance record (recorded only, never PASS/FAIL)."""))

# ---- narrative: the default changed from v1 to v1b ----
pairs.append((
"""# Why base is menuid 5 and not 1: v1 took number 1 (it is the level the user is
# asked to pick - "item 15 -> 1"), and item 15 reserves 4 for the custom
# threshold, so the pre-existing rows keep 2/3 and base moved to 5. The menu
# prints this table verbatim, so the numbers on screen come from here.""",
"""#  Why base is menuid 5 and not 1: v1 took number 1 (it WAS the level the user was
#  asked to pick - "item 15 -> 1"), and item 15 reserves 4 for the custom
#  threshold, so the pre-existing rows keep 2/3 and base moved to 5. The menu
#  prints this table verbatim, so the numbers on screen come from here.
# v1b took 7 - the next free number - and item 15's bare-Enter default moved from
# 1 (v1) to 7 (v1b) with it; no existing row changed numbers.""" ))

# ---- the data row itself (pure ASCII) ----
pairs.append((
"""6|loud|0.050|0.05|1|build-test-loud|sdkconfig.console-test-loud|LOUD level (2026-09-29): v1 touch + shake 0.050 with the playback volume pinned to 100""",
"""6|loud|0.050|0.05|1|build-test-loud|sdkconfig.console-test-loud|LOUD level (2026-09-29): v1 touch + shake 0.050 with the playback volume pinned to 100 (A/B only - v1b supersedes it)
7|v1b|0.050|0.05|9|build-test-v1b|sdkconfig.console-test-v1b|FINAL (2026-09-29 late night, default of item 15): touch 0.050 (= v1, "just right") + shake only a little above stock + playback volume 100"""))

for i, (a, b) in enumerate(pairs, 1):
    a2, b2 = J(a), J(b)
    n = t.count(a2)
    if n != 1:
        print('FAIL pair %d count=%d : %r' % (i, n, a2[:90]))
        sys.exit(1)
    t = t.replace(a2, b2)

open(p, 'wb').write(t.encode('utf-8'))
print('touch-levels.txt OK, pairs: %d' % len(pairs))
