# -*- coding: utf-8 -*-
"""修 build-test-sens.bat 里两处与真实 sdkconfig 不符的话术（GBK 字节级替换，保住 GBK+CRLF）。

真实情况：档3/档4 的 sdkconfig 里 CONFIG_TOUCH_BUTTON_SENSOR_SCALE_FACTOR 保持 100，
没有改成 1000。原来那句 "scale 100->1000" 是错的，会让用户以为改过。
"""
import sys

P = r'C:\AITOY\build-test-sens.bat'

PAIRS = [
    ('smooth 400->600、baseline 100->40、scale 100->1000',
     'smooth 400->600、baseline 100->40'),
    ('set VARIANT=档3 阈值0.015 + charge468/8ms/smooth600/baseline40/scale1000',
     'set VARIANT=档3 阈值0.015 + charge468/8ms/smooth600/baseline40'),
]

raw = open(P, 'rb').read()
# 自检：先确认这份确实是 GBK + CRLF
txt = raw.decode('gbk')
assert b'\r\n' in raw
bare = 0
for i, b in enumerate(raw):
    if b == 0x0A and (i == 0 or raw[i - 1] != 0x0D):
        bare += 1
assert bare == 0, 'bare LF found: %d' % bare

for old, new in PAIRS:
    assert txt.count(old) == 1, 'expected exactly 1 occurrence of %r, got %d' % (old, txt.count(old))
    txt = txt.replace(old, new, 1)

out = txt.encode('gbk')
open(P, 'wb').write(out)

chk = open(P, 'rb').read()
chk.decode('gbk')
bare = sum(1 for i, b in enumerate(chk) if b == 0x0A and (i == 0 or chk[i - 1] != 0x0D))
print('OK bytes %d -> %d  CR=%d LF=%d bareLF=%d' % (len(raw), len(chk), chk.count(b'\r'), chk.count(b'\n'), bare))
print('re-read check: scale occurrences =', chk.decode('gbk').lower().count('scale'))
