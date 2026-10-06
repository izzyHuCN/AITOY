# -*- coding: utf-8 -*-
import difflib
P = r'C:\AITOY\ESP-Spot测试菜单.bat'
B = r'C:\AITOY\_tmp\_menu_before_edit.bat'
a = open(B,'rb').read(); b = open(P,'rb').read()
print('before bytes=%d  after bytes=%d' % (len(a), len(b)))
print('BOM? before=%s after=%s' % (a[:3]==b'\xef\xbb\xbf', b[:3]==b'\xef\xbb\xbf'))
print('CRLF? before CR=%d LF=%d | after CR=%d LF=%d' % (a.count(b'\r'), a.count(b'\n'), b.count(b'\r'), b.count(b'\n')))
ta = a.decode('gbk'); tb = b.decode('gbk')
print('gbk decode OK for both; extraneous CR? before=%d after=%d' % (ta.count('\r')-ta.count('\r\n'), tb.count('\r')-tb.count('\r\n')))
print('--- unified diff (decoded) ---')
for line in difflib.unified_diff(ta.split('\r\n'), tb.split('\r\n'), 'before', 'after', lineterm='', n=2):
    print(line)
