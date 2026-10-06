# -*- coding: utf-8 -*-
# 批量烧录计划.csv：末尾追加"小熊那块新板"一行（用户给的原文），旧两行一个字不动。
# 保持 UTF-8 BOM + CRLF（Excel 与 batch-flash.ps1 都按这个读）。
P = r'C:\AITOY\批量烧录计划.csv'
raw = open(P, 'rb').read()
txt = raw.decode('utf-8-sig')
newrow = 'd0:cf:13:31:64:f4,bear_r08,zh,测试灵敏度v1b,泰迪款·四触点=手/脚/肚子/头'
assert '\r\n' in txt and '\r' in txt
before = txt.split('\r\n')
assert len(before) == 44 and before[-1] == '', ('unexpected shape', len(before))
assert newrow not in txt, 'row already present'
body = txt.rstrip('\r\n') + '\r\n' + newrow + '\r\n'
out = body.encode('utf-8-sig')
open(P, 'wb').write(out)
b = open(P, 'rb').read()
print('BOM', b[:3] == b'\xef\xbb\xbf', 'CR', b.count(b'\r'), 'LF', b.count(b'\n'), 'bytes', len(b))
lines = b.decode('utf-8-sig').split('\r\n')
print('last three data lines:')
for l in lines[-4:]:
    if l: print('   ', l)
