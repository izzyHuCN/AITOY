# -*- coding: utf-8 -*-
# menu part-3: the flash-time hint block should follow the VOLUME (v1b/loud/custom), not the loud tag.
import sys

p = r'C:\AITOY\ESP-Spot测试菜单.bat'
t = open(p, 'rb').read().decode('gbk')


def J(s):
    return s.replace('\n', '\r\n')


pairs = []

pairs.append((
"""if /i "!LVTAG!"=="loud" (
    echo                 audio volume: 100 / 100 ^(codec gain -3.6dB, source ...^) volume default=100 pin=1
    echo                   ^(loud 档专有：第 1 层播放音量默认 100 且开机压过 NVS 旧值；
    echo                    第 16 项会把这一行抄进验收记录，只记录、不参与 PASS/FAIL^)
)""",
"""if "!LVVOL!"=="100" (
    echo                 audio volume: 100 / 100 ^(codec gain -3.6dB, source ...^) volume default=100 pin=1
    echo                   ^(本档第 1 层播放音量 = 100 拉满，且开机压过设备里记着的旧值；
    echo                    v1b / loud / 自定义档都是这样 —— 第 16 项会把这一行抄进验收记录，
    echo                    只记录、不参与 PASS/FAIL^)
) else (
    echo                 audio volume: !LVVOL! / 100 ^(codec gain -3.6dB, source ...^) volume default=!LVVOL! pin=!LVVOLPIN!
    echo                   ^(本档第 1 层播放音量 = !LVVOL!，没有压 NVS：设备里若存过别的值就以存的为准^)
)"""))

pairs.append((
"""echo                 motion desense: push_threshold_mg=... ^(v1=200 轻微 ｜ v2/v2s=300 ｜ base=150^)""",
"""echo                 motion desense: push_threshold_mg=... ^(v1b=180 ｜ v1=loud=200 ｜ v2/v2s=300 ｜ base/旧三档=150^)"""))

pairs.append((
"""echo        接下来把板子塞进玩偶里，按上面的顺序摸五个点；""",
"""echo        接下来把板子塞进玩偶里，按上面的顺序摸五个点（音量想核对就看第 16 项记录里的 audio volume 行）；"""))

for i, (a, b) in enumerate(pairs, 1):
    a2, b2 = J(a), J(b)
    n = t.count(a2)
    if n != 1:
        print('FAIL pair %d count=%d : %r' % (i, n, a2[:80]))
        sys.exit(1)
    t = t.replace(a2, b2)

open(p, 'wb').write(t.encode('gbk'))
print('menu part-3 OK, pairs: %d' % len(pairs))
