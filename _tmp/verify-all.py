# -*- coding: utf-8 -*-
"""汇总三个档位固件 + 生产四变体的验证证据（只读，不动任何文件）"""
import hashlib
import os
import sys

XZ = r'C:\AITOY\esp-spot\example\xiaozhi_wakeword_up'
APP_PART = 0x3F0000  # ota_0 in partitions/v2/16m.csv

BASELINE_PROD = {  # (size, mtime, md5) captured before any work
    'build/xiaozhi.bin': (2326832, '2026-09-28 13:46:47', 'd980b0cb8d758297505e16daa302e036'),
    'build-en/xiaozhi.bin': (2948240, '2026-09-28 13:47:36', '958ca9a071b5dd287a5ada6a3f5d0987'),
    'build-console/xiaozhi.bin': (2300512, '2026-09-28 23:23:41', 'd5517c2a739dc7630db5ea2a0cb06953'),
    'build-console-en/xiaozhi.bin': (2922016, '2026-09-28 13:49:13', 'df07d6c35c0ada80f7f597c06f256bb9'),
    'build-test/xiaozhi.bin': (2300752, '2026-09-28 22:29:26', 'fabcaa9f374efc420f2ea07e72d02d57'),
}
BASELINE_SDKCONF = {
    'sdkconfig': 'df579923c6a6272e626bdb68e68f73f5',
    'sdkconfig.en': '8cd97ecbcc6e1113a744532ba9e72551',
    'sdkconfig.console': 'd4beaa3f9d27d67b87cef1ed27988f9e',
    'sdkconfig.console-en': '01c96c2c72c823f926e21fd4a75f38f4',
}
LEVELS = {
    2: dict(milli=35, text='0.035', charge=None, period=None),
    3: dict(milli=15, text='0.015', charge=468, period=8),
    4: dict(milli=8, text='0.008', charge=468, period=8),
}


def md5(p):
    h = hashlib.md5()
    with open(p, 'rb') as f:
        for chunk in iter(lambda: f.read(1 << 20), b''):
            h.update(chunk)
    return h.hexdigest()


def mtime(p):
    import time
    return time.strftime('%Y-%m-%d %H:%M:%S', time.localtime(os.path.getmtime(p)))


def grep_bin(p, needles):
    d = open(p, 'rb').read()
    return {n: (n.encode('utf-8') in d) for n in needles}


print('=' * 76)
print(' 三档固件')
print('=' * 76)
ok = True
for lvl, c in sorted(LEVELS.items()):
    d = os.path.join(XZ, 'build-test-s%d' % lvl)
    b = os.path.join(d, 'xiaozhi.bin')
    print('--- 档%d  (%s) ---' % (lvl, b))
    if not os.path.exists(b):
        print('    !!! 还没有编出来')
        ok = False
        continue
    sz = os.path.getsize(b)
    free = APP_PART - sz
    print('    size=%d bytes   mtime=%s   md5=%s' % (sz, mtime(b), md5(b)))
    print('    app 分区 0x%X=%d 字节, 余 %d 字节 (%.1f%%)' % (APP_PART, APP_PART, free, 100.0 * free / APP_PART))
    needles = ['touch sensitivity: threshold=%s' % c['text'], 'sens level %d' % lvl,
               'TOUCH TEST MAPPING', 'touch pads ready']
    for n, found in grep_bin(b, needles).items():
        print('    [%s] %s' % ('FOUND  ' if found else 'MISSING', n))
        ok = ok and found
    # 反向检查：不能出现别的档
    for other, oc in sorted(LEVELS.items()):
        if other == lvl:
            continue
        bad = ('touch sensitivity: threshold=%s (sens level %d)' % (oc['text'], other)).encode()
        if bad in open(b, 'rb').read():
            print('    !!! bin 里还有别档的串: %s' % bad.decode())
            ok = False
    # sdkconfig.h 里的档位值
    sh = os.path.join(d, 'config', 'sdkconfig.h')
    if os.path.exists(sh):
        txt = open(sh, encoding='utf-8', errors='replace').read()
        for line in ['CONFIG_ESP_SPOT_TOUCH_THRESHOLD_MILLI %d' % c['milli'],
                     'CONFIG_ESP_SPOT_TOUCH_SENS_LEVEL %d' % lvl]:
            print('    [%s] sdkconfig.h: #define %s' % ('OK ' if line in txt else 'NO ', line))
            ok = ok and (line in txt)
        if c['charge'] is not None:
            for line in ['CONFIG_ESP_SPOT_TOUCH_CHARGE_TIMES %d' % c['charge'],
                         'CONFIG_ESP_SPOT_TOUCH_SAMPLE_PERIOD_MS %d' % c['period'],
                         'CONFIG_TOUCH_BUTTON_SENSOR_SMOOTH_COEF_X1000 600',
                         'CONFIG_TOUCH_BUTTON_SENSOR_BASELINE_COEF_X1000 40']:
                print('    [%s] sdkconfig.h: #define %s' % ('OK ' if line in txt else 'NO ', line))
                ok = ok and (line in txt)
        # 生产缺符号保护：必须有 fallback
    print()

print('=' * 76)
print(' 生产四变体 + build-test（必须与开工前完全一致）')
print('=' * 76)
for rel, (bsz, bmt, bmd5) in BASELINE_PROD.items():
    p = os.path.join(XZ, rel.replace('/', os.sep))
    if not os.path.exists(p):
        print('!!! 不存在: %s' % p)
        ok = False
        continue
    sz, mt, md = os.path.getsize(p), mtime(p), md5(p)
    same = (sz == bsz) and (mt == bmt) and (md == bmd5)
    print('%-28s size=%d(%s)  mtime=%s(%s)  md5=%s(%s)' % (
        rel, sz, 'same' if sz == bsz else 'CHANGED',
        mt, 'same' if mt == bmt else 'CHANGED',
        md[:16], 'same' if md == bmd5 else 'CHANGED'))
    ok = ok and same

print()
print('=' * 76)
print(' 四份生产 sdkconfig（必须与开工前一致）')
print('=' * 76)
for rel, bmd5 in BASELINE_SDKCONF.items():
    p = os.path.join(XZ, rel)
    md = md5(p)
    print('%-24s md5=%s (%s)' % (rel, md, 'same' if md == bmd5 else 'CHANGED'))
    ok = ok and (md == bmd5)

print()
print('RESULT:', 'ALL CHECKS PASSED' if ok else 'SOMETHING IS WRONG')
sys.exit(0 if ok else 1)
