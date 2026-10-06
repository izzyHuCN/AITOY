# -*- coding: utf-8 -*-
"""快照：生产四变体的 bin + sdkconfig + 共享文件的 大小/mtime/hash。
只读，不写工程目录。用法：python _snap.py before|after
"""
import hashlib
import os
import sys

XZ = r'C:\AITOY\esp-spot\example\xiaozhi_wakeword_up'

TARGETS = []
for b in ('build', 'build-en', 'build-console', 'build-console-en', 'build-test'):
    TARGETS.append(os.path.join(XZ, b, 'xiaozhi.bin'))
for s in ('sdkconfig', 'sdkconfig.en', 'sdkconfig.console', 'sdkconfig.console-en',
          'sdkconfig.console-test'):
    TARGETS.append(os.path.join(XZ, s))
# shared, touched by any build in this project dir
TARGETS.append(os.path.join(XZ, 'dependencies.lock'))
TARGETS.append(os.path.join(XZ, 'sdkconfig.old'))

tag = sys.argv[1]
out = []
for p in TARGETS:
    rel = os.path.relpath(p, r'C:\AITOY')
    if not os.path.exists(p):
        out.append('%-64s MISSING' % rel)
        continue
    st = os.stat(p)
    h = hashlib.md5(open(p, 'rb').read()).hexdigest()
    out.append('%s|%d|%d|%s' % (rel, st.st_size, int(st.st_mtime), h))

dest = r'C:\AITOY\_tmp\_snap_%s.txt' % tag
with open(dest, 'w', encoding='utf-8', newline='\n') as f:
    f.write('\n'.join(out) + '\n')
print('wrote', dest)
for line in out:
    print(line)
