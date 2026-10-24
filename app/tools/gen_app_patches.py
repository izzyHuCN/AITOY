# -*- coding: utf-8 -*-
"""把当前工作树的 App 侧候选改动导成**可 apply 的补丁**（不提交、不改工作树内容）。

为什么不用 PowerShell 的 Out-File / Set-Content：
  Windows PowerShell 5.1 的 `-Encoding utf8` 会写 **UTF-8 BOM**，并把换行转成 CRLF；
  git 补丁带 BOM/CRLF 后 `git apply` 直接报 `patch does not apply`（2026-10-14 踩到）。
  这里用二进制方式写字节，保证 `git apply --check -R` 能通过。

用法：python app/tools/gen_app_patches.py
产出：app/候选diff_20261014/D1D2-app-candidates-v2.patch
"""
import io
import os
import subprocess
import sys

sys.stdout.reconfigure(encoding='utf-8')

REPO = r'C:\AITOY\app\flutter_app'
OUT_DIR = r'C:\AITOY\app\候选diff_20261014'
PATCH = os.path.join(OUT_DIR, 'D1D2-app-candidates-v2.patch')
NEW_FILES = [
    'lib/config/api_address.dart',
    'test/api_address_test.dart',
    'tool/release_preflight.ps1',
]


def git(*args, binary=False):
    p = subprocess.run(['git', '-C', REPO] + list(args), capture_output=True)
    if p.returncode != 0 and not binary:
        sys.stdout.write(p.stderr.decode('utf-8', 'replace'))
    return p.stdout if binary else p.stdout.decode('utf-8', 'replace')


os.makedirs(OUT_DIR, exist_ok=True)

status_before = git('status', '--porcelain=v1')
print('--- 补丁生成前 git status ---')
print(status_before.rstrip())

git('add', '-N', *NEW_FILES)
raw = git('diff', 'HEAD', '--binary', binary=True)
git('reset', '-q')

with open(PATCH, 'wb') as f:
    f.write(raw)
print('WROTE %s  (%d B%s)' % (PATCH, len(raw), '，无 BOM' if not raw.startswith(b'\xef\xbb\xbf') else '，⚠ 含 BOM'))

stat = git('diff', '--stat', 'HEAD')
print('--- diffstat ---')
print(stat.rstrip())

chk = subprocess.run(['git', '-C', REPO, 'apply', '--check', '-R', PATCH], capture_output=True)
print('REVERSE_CHECK_EXIT=%d' % chk.returncode)
if chk.returncode != 0:
    print(chk.stderr.decode('utf-8', 'replace'))
print('--- 补丁生成后 git status（应与前一致） ---')
print(git('status', '--porcelain=v1').rstrip())
sys.exit(chk.returncode)
