# -*- coding: utf-8 -*-
# batch-flash.ps1: accept the v1b firmware type (the new item-15 default), same shape as v1.
# UTF-8 BOM + LF must be preserved.
import sys

p = r'C:\AITOY\tools\batch-flash.ps1'
raw = open(p, 'rb').read()
bom = raw[:3] == b'\xef\xbb\xbf'
t = raw.decode('utf-8-sig')
BS = chr(92)

OLD = ('    "测试灵敏度v1" = [pscustomobject]@{' + chr(10) +
       '        Bat = "build-test-sens.bat"; Args = @("v1", "flash"); Bin = "build-test-v1' + BS + 'xiaozhi.bin"' + chr(10) +
       '        LangCode = "cn"; Desc = "中文唤醒 + 触摸测试映射 + 阈值0.050 + 摇晃轻微降敏（本次主推）"' + chr(10) +
       '    }')

NEW = ('    # 2026-09-29 深夜**定稿档** v1b：触摸 0.050（= v1，用户说"恰到好处"不动）、' + chr(10) +
       '    # 摇晃只比原始值低一点点（0.18g/45ms/58dps/1.9g/3 峰/700ms/1.2s）、第 1 层播放音量 100 拉满' + chr(10) +
       '    # —— 测试菜单第 15 项的默认档（回车即选它）。' + chr(10) +
       '    "测试灵敏度v1b" = [pscustomobject]@{' + chr(10) +
       '        Bat = "build-test-sens.bat"; Args = @("v1b", "flash"); Bin = "build-test-v1b' + BS + 'xiaozhi.bin"' + chr(10) +
       '        LangCode = "cn"; Desc = "中文唤醒 + 触摸测试映射 + 阈值0.050 + 摇晃只比原始低一点点 + 音量100（定稿档）"' + chr(10) +
       '    }' + chr(10) +
       '    "测试灵敏度v1" = [pscustomobject]@{' + chr(10) +
       '        Bat = "build-test-sens.bat"; Args = @("v1", "flash"); Bin = "build-test-v1' + BS + 'xiaozhi.bin"' + chr(10) +
       '        LangCode = "cn"; Desc = "中文唤醒 + 触摸测试映射 + 阈值0.050 + 摇晃轻微降敏（上一版，留作对照）"' + chr(10) +
       '    }')

if t.count(OLD) != 1:
    print('FAIL: v1 entry not found exactly once (count=%d)' % t.count(OLD))
    sys.exit(1)
t = t.replace(OLD, NEW)

OLD2 = '只能是 生产中文 / 生产英文 / 测试触摸 / 测试灵敏度v1 /'
NEW2 = '只能是 生产中文 / 生产英文 / 测试触摸 / 测试灵敏度v1b / 测试灵敏度v1 /'
if t.count(OLD2) != 1:
    print('FAIL: the type list in the error message not found (count=%d)' % t.count(OLD2))
    sys.exit(1)
t = t.replace(OLD2, NEW2)

out = t.encode('utf-8')
open(p, 'wb').write((b'\xef\xbb\xbf' if bom else b'') + out)
print('batch-flash.ps1 patched, BOM kept:', bom)
