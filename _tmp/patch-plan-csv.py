# -*- coding: utf-8 -*-
"""给批量烧录计划表的说明块补上三档灵敏度固件（只改 # 开头的说明行，不动表头/不动任何一行板子）"""
p = r'C:\AITOY\批量烧录计划.csv'
raw = open(p, 'rb').read()
bom = raw[:3] == b'\xef\xbb\xbf'
t = raw.decode('utf-8-sig')
nl = '\r\n'

old = ('#    固件类型    生产中文 / 生产英文 / 测试触摸' + nl +
       '#                生产中文 = build-console.bat cn flash（中文唤醒 + 智控台线路）' + nl +
       '#                生产英文 = build-console.bat en flash（英文唤醒 + 智控台线路）' + nl +
       '#                测试触摸 = build-test.bat flash（中文唤醒 + 智控台 + IO13=hand_1/2、IO14=foot_1/2；' + nl +
       '#                           只对 zh 有意义 —— 这份固件是中文唤醒的，配 en/es 包永远唤不醒）' + nl)

new = ('#    固件类型    生产中文 / 生产英文 / 测试触摸 / 测试灵敏度2 / 测试灵敏度3 / 测试灵敏度4' + nl +
       '#                生产中文 = build-console.bat cn flash（中文唤醒 + 智控台线路）' + nl +
       '#                生产英文 = build-console.bat en flash（英文唤醒 + 智控台线路）' + nl +
       '#                测试触摸 = build-test.bat flash（中文唤醒 + 智控台 + IO13=hand_1/2、IO14=foot_1/2；' + nl +
       '#                           只对 zh 有意义 —— 这份固件是中文唤醒的，配 en/es 包永远唤不醒）' + nl +
       '#                测试灵敏度2/3/4 = build-test-sens.bat 2|3|4 flash（同一份测试映射固件，只把触摸' + nl +
       '#                           阈值调低：0.035 / 0.015 / 0.008；档3、档4 另把触摸时序参数调灵。' + nl +
       '#                           各自编在 build-test-s2 / s3 / s4，互不覆盖；也**不动** build-test。' + nl +
       '#                           这三档同样是中文唤醒，只对 zh 有意义。' + nl +
       '#                           先跑测试菜单第 14 项读数，再决定烧哪一档 —— 见 触摸灵敏度调试.md' + nl)

assert old in t, 'comment block anchor not found'
t = t.replace(old, new, 1)

out = t.encode('utf-8')
if bom:
    out = b'\xef\xbb\xbf' + out
open(p, 'wb').write(out)
print('patched', p, len(raw), '->', len(out), 'bytes; BOM kept:', bom)
