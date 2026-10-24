# -*- coding: utf-8 -*-
"""两份 products.json / assets 副本的**只读对账**（2026-10-14 用户要求：更新须同步且哈希对账）。

背景：`app\\data`、`app\\assets` 与 `app\\flutter_app\\data`、`app\\flutter_app\\assets`
是**复制**而非链接（实测不是 reparse point），所以改一边不同步 = App 打包的仍是旧目录。
本脚本只读比对，不改任何文件；不一致就 exit 1（可直接挂到发布前置检查里）。

用法：python app/tools/check_products_sync.py
"""
import hashlib
import io
import os
import sys

sys.stdout.reconfigure(encoding='utf-8')

ROOT = r'C:\AITOY\app'
PAIRS = [
    (os.path.join(ROOT, 'data', 'products.json'),
     os.path.join(ROOT, 'flutter_app', 'data', 'products.json'),
     'products.json'),
]
DIR_PAIRS = [
    (os.path.join(ROOT, 'assets', 'products'),
     os.path.join(ROOT, 'flutter_app', 'assets', 'products'),
     'assets/products'),
    (os.path.join(ROOT, 'assets', 'lottie'),
     os.path.join(ROOT, 'flutter_app', 'assets', 'lottie'),
     'assets/lottie'),
]


def sha256(path):
    h = hashlib.sha256()
    with io.open(path, 'rb') as f:
        for chunk in iter(lambda: f.read(1 << 20), b''):
            h.update(chunk)
    return h.hexdigest()


def tree(root):
    out = {}
    for dirpath, _dirnames, filenames in os.walk(root):
        for fn in filenames:
            full = os.path.join(dirpath, fn)
            out[os.path.relpath(full, root).replace('\\', '/')] = sha256(full)
    return out


problems = []
for a, b, label in PAIRS:
    if not os.path.exists(a) or not os.path.exists(b):
        problems.append('%s：一侧缺失（%s / %s）' % (label, a, b))
        continue
    ha, hb = sha256(a), sha256(b)
    if ha != hb:
        problems.append('%s 不一致：\n    %s  %s\n    %s  %s' % (label, a, ha, b, hb))
    else:
        print('OK  %s  %s  (%d B)' % (label, ha, os.path.getsize(a)))

for a, b, label in DIR_PAIRS:
    if not os.path.isdir(a) or not os.path.isdir(b):
        print('--  %s：目录不存在，跳过（%s / %s）' % (label, a, b))
        continue
    ta, tb = tree(a), tree(b)
    onlya = sorted(set(ta) - set(tb))
    onlyb = sorted(set(tb) - set(ta))
    diff = sorted(k for k in set(ta) & set(tb) if ta[k] != tb[k])
    if onlya or onlyb or diff:
        msg = ['%s 目录不一致（%d 个文件）：' % (label, len(set(ta) | set(tb)))]
        for k in onlya:
            msg.append('    只在 %s： %s' % (a, k))
        for k in onlyb:
            msg.append('    只在 %s： %s' % (b, k))
        for k in diff:
            msg.append('    内容不同： %s' % k)
        problems.append('\n'.join(msg))
    else:
        print('OK  %s  %d 个文件逐字节一致' % (label, len(ta)))

print('')
if problems:
    print('✗ 副本不同步 —— 改完必须同步两侧（否则 App 打包的仍是旧副本）：')
    for p in problems:
        print('  - ' + p)
    sys.exit(1)
print('✓ 所有副本同步（哈希对账通过）')
