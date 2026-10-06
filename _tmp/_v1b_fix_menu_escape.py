# -*- coding: utf-8 -*-
# cmd escaping fixes on the item-15/16 screens (found by the item-15 dry run):
#   a raw ">" or "<" in an echo line is a REDIRECTION to cmd, so the text is eaten and
#   cmd prints "系统找不到指定的文件。" instead - the escape is ^> / ^<.
import sys

p = r'C:\AITOY\ESP-Spot测试菜单.bat'
t = open(p, 'rb').read().decode('gbk')
CR = chr(13)
LF = chr(10)

pairs = [
    # (old, new) - all three are display-only lines
    ('echo   [说明] v1b（定稿）= 触摸用 v1 的 0.050 + 摇晃"比一开始只低一点点" + 播放音量 100；' + LF +
     'echo          v1 = 只比基线低一小步（0.06 -> 0.05）+ 摇晃轻微降敏（0.15g -> 0.20g ...）；',
     'echo   [说明] v1b（定稿）= 触摸用 v1 的 0.050 + 摇晃"比一开始只低一点点" + 播放音量 100；' + LF +
     'echo          v1 = 只比基线低一小步（0.06 -^> 0.05）+ 摇晃轻微降敏（0.15g -^> 0.20g ...）；'),

    ('echo            第 2 层 = codec/功放模拟基准（ES8311 pa 5.0V / dac 3.3V -> -3.6dB 固定增益）',
     'echo            第 2 层 = codec/功放模拟基准（ES8311 pa 5.0V / dac 3.3V -^> -3.6dB 固定增益）'),

    ('echo                 -^> 第 16 项按**阈值数值** !LVTH! 比对（容差 0.001）：文本若是 <unlisted> 也算过，',
     'echo                 -^> 第 16 项按**阈值数值** !LVTH! 比对（容差 0.001）：文本若是 ^<unlisted^> 也算过，'),

    # item 16 runner: the built-in fallback level is v1b now
    ('echo   档位：没有 _tmp\\touch-level.txt —— 先跑第 15 项选档；脚本会按默认 v1 判。',
     'echo   档位：没有 _tmp\\touch-level.txt —— 先跑第 15 项选档；脚本会按默认 v1b 判（阈值 0.050）。'),
]

for i, (a, b) in enumerate(pairs, 1):
    a2 = a.replace(LF, CR + LF)
    b2 = b.replace(LF, CR + LF)
    n = t.count(a2)
    if n != 1:
        print('FAIL pair %d count=%d' % (i, n))
        sys.exit(1)
    t = t.replace(a2, b2)

open(p, 'wb').write(t.encode('gbk'))
print('escaping fixes applied: %d' % len(pairs))
