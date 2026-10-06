import re
p = r'C:\AITOY\ESP-Spot测试菜单.bat'
t = open(p, 'rb').read().decode('gbk')
TAB = chr(9)
BS  = chr(92)
n = t.count(TAB)
t = t.replace(TAB, BS + 't')
open(p, 'wb').write(t.encode('gbk'))
b = open(p, 'rb').read()
print('replaced tabs =', n)
print('BOM =', b[:3] == b'\xef\xbb\xbf', 'CRLF =', b.count(b'\r\n'), 'LF =', b.count(b'\n'), 'size =', len(b))
tt = b.decode('gbk')
print('control chars left =', len(re.findall('[%s]' % ''.join(chr(c) for c in (7,8,9,11,12)), tt)))
for ln in tt.split('\r\n'):
    if 'touch-test-verify' in ln:
        print(repr(ln))
