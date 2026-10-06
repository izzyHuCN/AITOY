# -*- coding: utf-8 -*-
"""只读：检查 C:\AITOY 下（根目录 + tools + doll-voice）每个 .bat 的编码与换行。

判据（用户要求）：GBK 严格可解 + 无裸 LF + 行尾 CRLF。
"""
import glob
import os
import sys

ROOTS = [r'C:\AITOY', r'C:\AITOY\tools', r'C:\AITOY\doll-voice', r'C:\AITOY\deploy',
         r'C:\AITOY\christmas-assets', r'C:\AITOY\xiaozhi-server', r'C:\AITOY\app']
SKIP = ('_tmp', 'node_modules', '.git', 'flutter_app\\build', 'esp-spot', 'esp-idf-5.5', 'esp-adf',
        'doll-product', 'xiaozhi-server\\data')

fails = []
files = []
for r in ROOTS:
    if not os.path.isdir(r):
        continue
    for pat in ('*.bat', '*.cmd'):
        for p in glob.glob(os.path.join(r, pat)):
            files.append(p)
for r in [r'C:\AITOY\tools', r'C:\AITOY\doll-voice']:
    for p in glob.glob(os.path.join(r, '**', '*.bat'), recursive=True):
        files.append(p)

seen = set()
for p in sorted(files):
    if p in seen:
        continue
    seen.add(p)
    rel = os.path.relpath(p, r'C:\AITOY')
    if any(s in rel for s in SKIP):
        continue
    d = open(p, 'rb').read()
    bare = sum(1 for i, b in enumerate(d) if b == 0x0A and (i == 0 or d[i - 1] != 0x0D))
    cr, lf = d.count(b'\r'), d.count(b'\n')
    bom = d[:3] == b'\xef\xbb\xbf'
    try:
        d.decode('gbk')
        gbk = True
    except Exception:
        gbk = False
    ok = gbk and bare == 0 and cr == lf and not bom
    print('%-46s GBK=%-5s CR=%-4d LF=%-4d bareLF=%-3d BOM=%-5s %s' % (
        rel, gbk, cr, lf, bare, bom, 'OK' if ok else '*** FAIL ***'))
    if not ok:
        fails.append(rel)

print()
print('TOTAL=%d  failed=%d' % (len(seen), len(fails)))
for f in fails:
    print('  !!', f)
sys.exit(1 if fails else 0)
