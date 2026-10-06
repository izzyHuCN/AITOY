# -*- coding: utf-8 -*-
"""从真实的 config.h 里抽出触摸阈值那段宏，用真编译器预处理，核对 tag 文本。

只读 config.h；不写工程目录。产出的探针文件放 _tmp。
"""
import io
import os
import re
import subprocess
import sys

XZ = r'C:\AITOY\esp-spot\example\xiaozhi_wakeword_up'
cfgh = os.path.join(XZ, r'main\boards\esp-spot\config.h')
GCC = r'C:\Espressif\tools\xtensa-esp-elf\esp-14.2.0_20260121\xtensa-esp-elf\bin\xtensa-esp32s3-elf-gcc.exe'

src = open(cfgh, 'r', encoding='utf-8', newline='').read().replace('\r\n', '\n')

# 取 #ifndef CONFIG_ESP_SPOT_TOUCH_THRESHOLD_MILLI 到 DOLL_TOUCH_SENS_TAG 结束
start = src.index('#ifndef CONFIG_ESP_SPOT_TOUCH_THRESHOLD_MILLI')
end = src.index('#define DOLL_TOUCH_SENS_TAG')
end = src.index('\n', src.index('(DOLL_TOUCH_SENS_LEVEL)', end))
block = src[start:end + 1]
assert 'DOLL_TOUCH_THRESHOLD_TEXT' in block and 'DOLL_TOUCH_SENS_TAG' in block
print('extracted %d bytes of the real macro block' % len(block))

LEVELS = [(60, 0, '0.060'), (35, 2, '0.035'), (15, 3, '0.015'), (8, 4, '0.008')]

probe = os.path.join(r'C:\AITOY\_tmp', '_macro_probe2.c')
ok = True
for milli, level, expect_printf in LEVELS:
    body = ('#define CONFIG_ESP_SPOT_TOUCH_THRESHOLD_MILLI %d\n'
            '#define CONFIG_ESP_SPOT_TOUCH_SENS_LEVEL %d\n' % (milli, level)) + block
    body += '\nTAG: DOLL_TOUCH_SENS_TAG\nVAL: DOLL_TOUCH_THRESHOLD\n'
    open(probe, 'w', encoding='utf-8', newline='\n').write(body)
    r = subprocess.run([GCC, '-E', '-P', probe], capture_output=True)
    out = r.stdout.decode('utf-8', 'replace')
    tag = [l for l in out.splitlines() if l.startswith('TAG:')]
    val = [l for l in out.splitlines() if l.startswith('VAL:')]
    tag = tag[0] if tag else '<none>'
    val = val[0] if val else '<none>'
    # 把 tag 里的相邻字符串字面量拼起来，模拟 C 的串接
    parts = re.findall(r'"([^"]*)"', tag)
    text = ''.join(parts)
    print('milli=%-3d level=%d -> %r   [%s] [%s]' % (milli, level, text, val[0], 'ok' if ('threshold=0.%s' % expect_printf.split('.')[1]) in text or ('threshold=' + expect_printf) in text else 'CHECK'))
    if ('threshold=' + expect_printf) not in text:
        ok = False
        print('   !! MISMATCH: tag says %r, printf(%%.3f) of %s says %s' % (text, val[0], expect_printf))
    if '( / ' in text or ' / ' in text:
        ok = False
        print('   !! MISMATCH: tag still contains an unevaluated expression')

print('RESULT:', 'ALL MATCH' if ok else 'MISMATCH FOUND')
sys.exit(0 if ok else 1)
