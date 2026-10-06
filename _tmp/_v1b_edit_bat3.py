# -*- coding: utf-8 -*-
# Part 3: tidy-up edits for build-test-sens.bat (GBK + CRLF).
import sys

p = r'C:\AITOY\build-test-sens.bat'
t = open(p, 'rb').read().decode('gbk')


def J(s):
    return s.replace('\n', '\r\n')


pairs = []

# loud block: drop the now-duplicated VOLUME/VOLPIN pair (the ones next to the knobs stay)
pairs.append((
"""    set SDKCONF=%XZ%\\sdkconfig.console-test-loud
    set VOLUME=100
    set VOLPIN=1
    set LOUDCHK=1""",
"""    set SDKCONF=%XZ%\\sdkconfig.console-test-loud
    set LOUDCHK=1"""))

# stale "主推" wording
pairs.append((
"""    set VARIANT=档v1 阈值0.050（基线0.06 只降一小步）+ 摇晃轻微降敏（本次主推）""",
"""    set VARIANT=档v1 阈值0.050（基线0.06 只降一小步）+ 摇晃轻微降敏（上一版主推，留作对照）"""))
pairs.append((
"""    set VARIANT=档v2 阈值0.035 + 时序加严 + 摇晃降敏（主推）""",
"""    set VARIANT=档v2 阈值0.035 + 时序加严 + 摇晃降敏（偏猛，留作对照）"""))

for i, (a, b) in enumerate(pairs, 1):
    a2, b2 = J(a), J(b)
    n = t.count(a2)
    if n != 1:
        print('FAIL pair %d count=%d : %r' % (i, n, a2[:70]))
        sys.exit(1)
    t = t.replace(a2, b2)

open(p, 'wb').write(t.encode('gbk'))
print('OK part-3, pairs applied: %d' % len(pairs))
