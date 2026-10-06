import io, os, sys

XZ = 'C:/AITOY/esp-spot/example/xiaozhi_wakeword_up/'

WANT = [
    'touch pads ready (test mapping)',
    'touch pads ready: nose=IO',
    'TOUCH TEST MAPPING',
    'touch pads ready (profile)',
    'touch sensitivity: threshold=',
    'motion desense:',
    'audio volume:',
    'volume default=',
    'this pack has no bgm',
    'clip %s is not in this doll',
    'play %s (%u bytes)',
]
PAD_LITS = ['nose_1.ogg', 'nose_long.ogg', 'hat_1.ogg', 'hand_1.ogg', 'hand_2.ogg',
            'foot_1.ogg', 'foot_2.ogg', 'belly_1.ogg', 'belly_4.ogg', 'neck_1.ogg',
            'head_1.ogg', 'head_2.ogg', 'hand_', 'foot_', 'belly_', 'head_']


def scan(path):
    if not os.path.exists(path):
        return None
    b = open(path, 'rb').read()
    t = b.decode('latin-1')
    return b, t


def main():
    bins = sys.argv[1:]
    for name in bins:
        p = name if os.path.isabs(name) else os.path.join(XZ, name)
        r = scan(p)
        print('===== %s' % p)
        if r is None:
            print('  MISSING')
            continue
        b, t = r
        print('  size=%d md5_pending' % len(b))
        for w in WANT:
            n = t.count(w)
            print('  %-38s x%d' % (w, n))
        for w in PAD_LITS:
            n = t.count(w)
            if n:
                print('    clip literal %-16s x%d' % (w, n))
        # 把 profile 那一行原样打出来
        i = t.find('touch pads ready (profile)')
        while i >= 0:
            j = t.find('\x00', i)
            seg = t[i:i + 120].split('\x00')[0]
            print('  PROFILE LITERAL: %r' % seg[:110])
            i = t.find('touch pads ready (profile)', i + 1)
        i = t.find('touch pads ready (test mapping)')
        if i >= 0:
            print('  LEGACY LITERAL : %r' % t[i:i + 120].split('\x00')[0][:110])
        i = t.find('touch pads ready: nose=IO')
        if i >= 0:
            print('  PROD LITERAL   : %r' % t[i:i + 120].split('\x00')[0][:110])
        i = t.find('TOUCH TEST MAPPING')
        if i >= 0:
            print('  TESTMAP LITERAL: %r' % t[i:i + 120].split('\x00')[0][:110])
        i = t.find('motion desense:')
        if i >= 0:
            print('  DESENSE LITERAL: %r' % t[i:i + 200].split('\x00')[0][:190])
        i = t.find('touch sensitivity: threshold=')
        if i >= 0:
            print('  SENS LITERAL   : %r' % t[i:i + 120].split('\x00')[0][:110])
        print()


main()
