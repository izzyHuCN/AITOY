import io, sys


def load(p):
    d = {}
    order = []
    for ln in io.open(p, encoding='utf-8'):
        f = ln.rstrip('\r\n').split('\t')
        if len(f) < 4:
            continue
        d[f[0]] = (f[1], f[2], f[3])
        order.append(f[0])
    return d, order


a, order = load(sys.argv[1])
b, _ = load(sys.argv[2])
bad = 0
for k in order:
    x = a.get(k)
    y = b.get(k)
    same = (x == y)
    if not same:
        bad += 1
    print('%-38s %s' % (k, 'SAME' if same else 'CHANGED'))
    if not same:
        print('    before: %s' % (x,))
        print('    after : %s' % (y,))
print('')
print('changed files: %d / %d' % (bad, len(order)))
