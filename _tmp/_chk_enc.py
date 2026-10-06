import sys

def chk(path):
    d = open(path, 'rb').read()
    print('===', path.split('\\')[-1], '===')
    print('  bytes', len(d), 'CR', d.count(b'\r'), 'LF', d.count(b'\n'), 'BOM', d[:3] == b'\xef\xbb\xbf')
    for enc in ('gbk', 'utf-8'):
        try:
            d.decode(enc)
            print('  decodes as', enc, 'STRICT OK')
        except Exception as e:
            print('  ', enc, 'FAIL:', e)
    # bare LF = LF not preceded by CR
    bare = 0
    for i, b in enumerate(d):
        if b == 0x0A and (i == 0 or d[i-1] != 0x0D):
            bare += 1
    print('  bare LF count:', bare)

for p in sys.argv[1:]:
    chk(p)
