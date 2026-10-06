# -*- coding: utf-8 -*-
# batch-flash.ps1: accept the v1b firmware type (the new item-15 default), same shape as v1.
# UTF-8 BOM + LF must be preserved.
import sys

p = r'C:\AITOY\tools\batch-flash.ps1'
raw = open(p, 'rb').read()
bom = raw[:3] == b'\xef\xbb\xbf'
t = raw.decode('utf-8-sig')
BS = chr(92)

pairs = []

pairs.append((
'''    "测试灵敏度v1" = [pscustomobject]@{
        Bat = "build-test-sens.bat"; Args = @("v1", "flash"); Bin = "build-test-v1''' + BS + '''xiaozhi.bin"
        LangCode = "cn"; Desc = "中文唤醒 + 触摸测试映射 + 阈值0.050 + 摇晃轻微降敏（本次主推）"
    }''',
'''    # 2026-09-29 深夜**定稿档** v1b：触摸 0.050（= v1，用户说"恰到好处"不动）、
    # 摇晃只比原始值低一点点（0.18g/45ms/58dps/1.9g/3 峰/700ms/1.2s）、
    # 第 1 层播放音量 100 拉满 —— 测试菜单第 15 项的默认档（回车即选它）。
    "测试灵敏度v1b" = [pscustomobject]@{
        Bat = "build-test-sens.bat"; Args = @("v1b", "flash"); Bin = "build-test-v1b''' + BS + '''xiaozhi.bin"
        LangCode = "cn"; Desc = "中文唤醒 + 触摸测试映射 + 阈值0.050 + 摇晃只比原始低一点点 + 音量100（定稿档）"
    }
    "测试灵敏度v1" = [pscustomobject]@{
        Bat = "build-test-sens.bat"; Args = @("v1", "flash"); Bin = "build-test-v1''' + BS + '''xiaozhi.bin"
        LangCode = "cn"; Desc = "中文唤醒 + 触摸测试映射 + 阈值0.050 + 摇晃轻微降敏（上一版，留作对照）"
    }'''))

pairs.append((
'''只能 是 生产中文 / 生产英文 / 测试触摸 / 测试灵敏度v1 / 测试灵敏度base / 测试灵敏度v2 / 测试灵敏度v2s / 测试灵敏度2 / 测试灵敏度3 / 测试灵敏度4）''',
'''只能 是 生产中文 / 生产英文 / 测试触摸 / 测试灵敏度v1b / 测试灵敏度v1 / 测试灵敏度base / 测试灵敏度v2 / 测试灵敏度v2s / 测试灵敏度2 / 测试灵敏度3 / 测试灵敏度4）'''))

# that list is inside a message with a paren: keep the exact text by patching the fragment only
pairs.append((
'''只能是 生产中文 / 生产英文 / 测试触摸 / 测试灵敏度v1 / 测试灵敏度base / 测试灵敏度v2 / 测试灵敏度v2s / 测试灵敏度2 / 测试灵敏度3 / 测试灵敏度4）''',
'''只能是 生产中文 / 生产英文 / 测试触摸 / 测试灵敏度v1b / 测试灵敏度v1 / 测试灵敏度base / 测试灵敏度v2 / 测试灵敏度v2s / 测试灵敏度2 / 测试灵敏度3 / 测试灵敏度4）'''))

applied = 0
for i, (a, b) in enumerate(pairs, 1):
    if t.count(a) == 1:
        t = t.replace(a, b)
        applied += 1

# --- required: the hashtable entry must have landed ---
if '测试灵敏度v1b' not in t:
    print('FAIL: v1b entry not added')
    sys.exit(1)
# --- the type list in the error message must mention v1b too ---
if '测试灵敏度v1b / 测试灵敏度v1' not in t:
    print('WARN: the error-message type list may not mention v1b')

out = t.encode('utf-8')
open(p, 'wb').write((b'\xef\xbb\xbf' if bom else b'') + out)
print('batch-flash.ps1 patched (fragments applied: %d), BOM kept: %s' % (applied, bom))
