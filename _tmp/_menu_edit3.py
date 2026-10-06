# -*- coding: utf-8 -*-
# 第 16 项说明里"要求见到 TOUCH TEST MAPPING 与 touch pads ready (test mapping) 两行"这句
# 只对 santa 档（= 老测试映射固件）成立；产品档固件打的是 (profile) 那一行。
# 改成一句对两种情况都成立的话（判据在 touch-test-verify.ps1 的 A1b，这里只是说明文字）。
import sys
P = r'C:\AITOY\ESP-Spot测试菜单.bat'
raw = open(P, 'rb').read()
txt = raw.decode('gbk')
old = 'echo        并要求见到 TOUCH TEST MAPPING 与 touch pads ready (test mapping) 两行'
new = 'echo        并要求见到**产品档那一行**（touch pads ready ^(profile^): IO3=... ...）；santa 档另认老测试映射那两行'
n = txt.count(old)
if n != 1:
    print('FAIL: found %d (want 1)' % n); sys.exit(1)
txt = txt.replace(old, new)
out = txt.encode('gbk', 'strict')
open(P, 'wb').write(out)
b = open(P, 'rb').read()
print('OK; BOM', b[:3] == b'\xef\xbb\xbf', 'CR', b.count(b'\r'), 'LF', b.count(b'\n'), 'bytes', len(b))
