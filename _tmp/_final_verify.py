# -*- coding: utf-8 -*-
"""最终只读验收：三档灵敏度固件 + 生产四变体零影响 + 回归项。

基线来自本次会话自己抓的 _tmp/_snap_before.txt（不是别处抄来的数字）。
用法：python _final_verify.py
"""
import hashlib
import os
import re
import sys
import time

XZ = r'C:\AITOY\esp-spot\example\xiaozhi_wakeword_up'
SNAP = r'C:\AITOY\_tmp\_snap_before.txt'
APP_PART = 0x3F0000  # ota_0 in partitions/v2/16m.csv

LEVELS = {
    2: dict(milli=35, text='0.035', level=2, charge=234, period=11, smooth=400, baseline=100),
    3: dict(milli=15, text='0.015', level=3, charge=468, period=8, smooth=600, baseline=40),
    4: dict(milli=8, text='0.008', level=4, charge=468, period=8, smooth=600, baseline=40),
}

fails = []
notes = []


def md5(p):
    h = hashlib.md5()
    with open(p, 'rb') as f:
        for chunk in iter(lambda: f.read(1 << 20), b''):
            h.update(chunk)
    return h.hexdigest()


def mt(p):
    return time.strftime('%Y-%m-%d %H:%M:%S', time.localtime(os.path.getmtime(p)))


def check(cond, label, detail=''):
    if cond:
        print('  [OK ] %s' % label)
    else:
        print('  [BAD] %s  %s' % (label, detail))
        fails.append(label + ' ' + detail)


# ---------------------------------------------------------------- baseline
base = {}
for line in open(SNAP, encoding='utf-8').read().splitlines():
    if '|' not in line or line.endswith('MISSING'):
        continue
    rel, sz, mtime, h = line.split('|')
    base[os.path.normcase(rel)] = (int(sz), int(mtime), h)

print('=' * 78)
print(' 0. 生产四变体 + build-test 与开工前快照比对（零影响证据）')
print('=' * 78)
for rel in ['build', 'build-en', 'build-console', 'build-console-en', 'build-test']:
    key = os.path.normcase(os.path.join('esp-spot\\example\\xiaozhi_wakeword_up', rel, 'xiaozhi.bin'))
    p = os.path.join(XZ, rel, 'xiaozhi.bin')
    bsz, bmt, bh = base[key]
    sz, t, h = os.path.getsize(p), os.path.getmtime(p), md5(p)
    same = (sz == bsz) and (int(t) == bmt) and (h == bh)
    print('  %-16s size=%d %s | mtime=%s %s | md5=%s' % (
        rel, sz, 'same' if sz == bsz else 'CHANGED', mt(p),
        'same' if int(t) == bmt else 'CHANGED', h[:16]))
    check(same, '%s\\xiaozhi.bin 未变' % rel,
          'expected size=%d mtime=%s md5=%s' % (bsz, time.strftime('%Y-%m-%d %H:%M:%S', time.localtime(bmt)), bh[:16]))

print()
for rel in ['sdkconfig', 'sdkconfig.en', 'sdkconfig.console', 'sdkconfig.console-en',
            'sdkconfig.console-test', 'dependencies.lock']:
    key = os.path.normcase(os.path.join('esp-spot\\example\\xiaozhi_wakeword_up', rel))
    p = os.path.join(XZ, rel)
    bsz, bmt, bh = base[key]
    h = md5(p)
    print('  %-24s md5=%s %s' % (rel, h[:16], 'same' if h == bh else 'CHANGED'))
    check(h == bh, '%s 未变' % rel)

# ---------------------------------------------------------------- levels
print()
print('=' * 78)
print(' 1. 三档固件：存在性 / 大小 / app 分区余量 / bin 内自检串')
print('=' * 78)
for lvl, c in sorted(LEVELS.items()):
    d = os.path.join(XZ, 'build-test-s%d' % lvl)
    b = os.path.join(d, 'xiaozhi.bin')
    print('--- 档%d  阈值 %s  (%s) ---' % (lvl, c['text'], b))
    if not os.path.exists(b):
        check(False, '档%d bin 存在' % lvl, '还没有编出来')
        continue
    data = open(b, 'rb').read()
    sz = len(data)
    free = APP_PART - sz
    print('  size=%d bytes  mtime=%s' % (sz, mt(b)))
    print('  md5=%s' % md5(b))
    print('  app 分区 0x%X = %d 字节；余 %d 字节 (%.1f%%)' % (APP_PART, APP_PART, free, 100.0 * free / APP_PART))
    check(free > 0, '档%d 放得进 app 分区' % lvl)
    check(sz < 0x3F0000 * 0.95, '档%d 与分区上限还有 5%% 以上余量' % lvl, 'size=%d' % sz)

    tag = ('touch sensitivity: threshold=%s (sens level %d)' % (c['text'], lvl)).encode()
    check(tag in data, '档%d bin 内含完整自检串 %s' % (lvl, tag.decode()))
    check(('touch sensitivity: threshold=%s' % c['text']).encode() in data,
          '档%d bin 内含 touch sensitivity: threshold=%s' % (lvl, c['text']))
    check(('sens level %d' % lvl).encode() in data, '档%d bin 内含 sens level %d' % (lvl, lvl))
    check(b'TOUCH TEST MAPPING' in data, '档%d bin 内含 TOUCH TEST MAPPING' % lvl)
    # 反向：不该出现别档的阈值文本
    for other, oc in sorted(LEVELS.items()):
        if other == lvl:
            continue
        bad = ('touch sensitivity: threshold=%s (sens level %d)' % (oc['text'], other)).encode()
        check(bad not in data, '档%d bin 内无档%d 的串' % (lvl, other), bad.decode())
    check(b'touch sensitivity: threshold=0.0(60 / 10)' not in data,
          '档%d bin 内无 %s 这种未求值的算式串' % (lvl, '(60 / 10)'))

    sh = os.path.join(d, 'config', 'sdkconfig.h')
    if os.path.exists(sh):
        txt = open(sh, encoding='utf-8', errors='replace').read()
        for line in ['CONFIG_ESP_SPOT_TOUCH_THRESHOLD_MILLI %d' % c['milli'],
                     'CONFIG_ESP_SPOT_TOUCH_SENS_LEVEL %d' % c['level'],
                     'CONFIG_ESP_SPOT_TOUCH_CHARGE_TIMES %d' % c['charge'],
                     'CONFIG_ESP_SPOT_TOUCH_SAMPLE_PERIOD_MS %d' % c['period'],
                     'CONFIG_TOUCH_BUTTON_SENSOR_SMOOTH_COEF_X1000 %d' % c['smooth'],
                     'CONFIG_TOUCH_BUTTON_SENSOR_BASELINE_COEF_X1000 %d' % c['baseline']]:
            check(('#define ' + line) in txt, '档%d sdkconfig.h: %s' % (lvl, line))
    else:
        check(False, '档%d config/sdkconfig.h 存在' % lvl)
    print()

# ---------------------------------------------------------------- sdkconfig diffs
print('=' * 78)
print(' 2. 三份档位 sdkconfig 相对 sdkconfig.console-test 只差触摸行 + 都是 CRLF')
print('=' * 78)
ref = open(os.path.join(XZ, 'sdkconfig.console-test'), 'rb').read().replace(b'\r\n', b'\n').decode('utf-8')
for lvl in sorted(LEVELS):
    p = os.path.join(XZ, 'sdkconfig.console-test-s%d' % lvl)
    raw = open(p, 'rb').read()
    txt = raw.replace(b'\r\n', b'\n').decode('utf-8')
    nl = txt.split('\n')
    refn = ref.split('\n')
    added = [l for l in nl if l not in refn]
    removed = [l for l in refn if l not in nl]
    non_touch_add = [l for l in added if not re.search(r'TOUCH|触摸|sens|档|====|^#|^$', l)]
    non_touch_del = [l for l in removed if not re.search(r'TOUCH', l)]
    print('  sdkconfig.console-test-s%d: +%d/-%d 行；CR=%d LF=%d' % (
        lvl, len(added), len(removed), raw.count(b'\r'), raw.count(b'\n')))
    for l in added:
        print('      + %s' % l)
    for l in removed:
        print('      - %s' % l)
    check(raw.count(b'\r') == raw.count(b'\n'),
          '档%d sdkconfig 是 CRLF（CR 数 == LF 数）' % lvl,
          'CR=%d LF=%d' % (raw.count(b'\r'), raw.count(b'\n')))
    check(not non_touch_add, '档%d 新增行只有触摸相关' % lvl, repr(non_touch_add[:3]))
    check(not non_touch_del, '档%d 删除行只有触摸相关' % lvl, repr(non_touch_del[:3]))
    for must in ['CONFIG_ESP_SPOT_TOUCH_THRESHOLD_MILLI=%d' % LEVELS[lvl]['milli'],
                 'CONFIG_ESP_SPOT_TOUCH_SENS_LEVEL=%d' % lvl,
                 'CONFIG_ESP_SPOT_TOUCH_TEST_MAPPING=y',
                 'CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL=7']:
        check(must in txt, '档%d sdkconfig 含 %s' % (lvl, must))

print()
print('=' * 78)
print('RESULT:', 'ALL CHECKS PASSED' if not fails else 'FAILURES: %d' % len(fails))
for f in fails:
    print('   !!', f)
sys.exit(0 if not fails else 1)
