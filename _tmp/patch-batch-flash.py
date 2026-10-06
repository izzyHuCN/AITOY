# -*- coding: utf-8 -*-
"""把三档灵敏度固件加进批量烧录台（只加 FwMap 条目，不动列/不动表头检查）"""
p = r'C:\AITOY\tools\batch-flash.ps1'
raw = open(p, 'rb').read()
bom = raw[:3] == b'\xef\xbb\xbf'
t = raw.decode('utf-8-sig')

BS = chr(92)  # backslash, 不走转义

old = ('    "测试触摸" = [pscustomobject]@{' + chr(10) +
       '        Bat = "build-test.bat"; Args = @("flash"); Bin = "build-test' + BS + 'xiaozhi.bin"' + chr(10) +
       '        LangCode = "cn"; Desc = "中文唤醒 + 智控台 + 触摸测试映射（IO13=hand_1/2、IO14=foot_1/2）"' + chr(10) +
       '    }' + chr(10) +
       '}')

new = ('    "测试触摸" = [pscustomobject]@{' + chr(10) +
       '        Bat = "build-test.bat"; Args = @("flash"); Bin = "build-test' + BS + 'xiaozhi.bin"' + chr(10) +
       '        LangCode = "cn"; Desc = "中文唤醒 + 智控台 + 触摸测试映射（IO13=hand_1/2、IO14=foot_1/2）"' + chr(10) +
       '    }' + chr(10) +
       '    # 触摸灵敏度三档：与「测试触摸」同一份代码，只把触摸阈值（档3/4 另含时序参数）' + chr(10) +
       '    # 调低；各自编到 build-test-sN' + BS + '，互不覆盖，也不碰 build-test' + BS + '。' + chr(10) +
       '    # 先跑测试菜单第 14 项读数，再决定烧哪一档 —— 见 ' + BS + 'C:' + BS + 'AITOY' + BS + '触摸灵敏度调试.md' + chr(10) +
       '    "测试灵敏度2" = [pscustomobject]@{' + chr(10) +
       '        Bat = "build-test-sens.bat"; Args = @("2", "flash"); Bin = "build-test-s2' + BS + 'xiaozhi.bin"' + chr(10) +
       '        LangCode = "cn"; Desc = "中文唤醒 + 触摸测试映射 + 阈值0.035（档2）"' + chr(10) +
       '    }' + chr(10) +
       '    "测试灵敏度3" = [pscustomobject]@{' + chr(10) +
       '        Bat = "build-test-sens.bat"; Args = @("3", "flash"); Bin = "build-test-s3' + BS + 'xiaozhi.bin"' + chr(10) +
       '        LangCode = "cn"; Desc = "中文唤醒 + 触摸测试映射 + 阈值0.015（档3，含时序加灵敏）"' + chr(10) +
       '    }' + chr(10) +
       '    "测试灵敏度4" = [pscustomobject]@{' + chr(10) +
       '        Bat = "build-test-sens.bat"; Args = @("4", "flash"); Bin = "build-test-s4' + BS + 'xiaozhi.bin"' + chr(10) +
       '        LangCode = "cn"; Desc = "中文唤醒 + 触摸测试映射 + 阈值0.008（档4，含时序加灵敏）"' + chr(10) +
       '    }' + chr(10) +
       '}')

assert old in t, 'FwMap anchor not found'
t = t.replace(old, new, 1)

old2 = '不认（只能是 生产中文 / 生产英文 / 测试触摸）'
new2 = '不认（只能是 生产中文 / 生产英文 / 测试触摸 / 测试灵敏度2 / 测试灵敏度3 / 测试灵敏度4）'
assert old2 in t, 'msg anchor'
t = t.replace(old2, new2, 1)

old3 = ('if ($row.FwType -eq "测试触摸" -and $row.Lang -ne "zh") {' + chr(10) +
        '        [void]$problems.Add(("固件类型是「测试触摸」，而语言是 {0} —— 这份测试固件是**中文唤醒**的，只对 zh 有意义" -f $row.Lang))')
new3 = ('if ($row.FwType.StartsWith("测试") -and $row.Lang -ne "zh") {' + chr(10) +
        '        [void]$problems.Add(("固件类型是「{1}」，而语言是 {0} —— 这些测试固件都是**中文唤醒**的，只对 zh 有意义" -f $row.Lang, $row.FwType))')
assert old3 in t, 'test-lang anchor'
t = t.replace(old3, new3, 1)

out = t.encode('utf-8')
if bom:
    out = b'\xef\xbb\xbf' + out
open(p, 'wb').write(out)
print('patched', p, len(raw), '->', len(out), 'bytes; BOM kept:', bom)
