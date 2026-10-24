# -*- coding: utf-8 -*-
"""Self-check after cleanup: does the test menu still point at existing scripts,
and are all key assets in place?

The menu references everything through %HERE% (its own folder), so both forms
are collected: C:\\AITOY\\... and %HERE%...
"""
import io
import os
import re

BS = chr(92)
ROOT = 'C:/AITOY'
menu_path = os.path.join(ROOT, 'ESP-Spot测试菜单.bat')
menu = io.open(menu_path, encoding='gbk', errors='replace').read()

names = set()
# C:\AITOY\... spelled out
for m in re.finditer(r'AITOY' + re.escape(BS) + r'([^"\s]*\.(?:bat|ps1|py|exe))', menu, re.I):
    names.add(m.group(1).replace('/', BS))
# %HERE%\... (resolved against the repo root; keep the sub-folder prefix)
for m in re.finditer(r'%HERE%([^"\s]*\.(?:bat|ps1|py|exe))', menu, re.I):
    names.add(m.group(1).replace('/', BS))

print('测试菜单引用的脚本（%d 个）:' % len(names))
missing = 0
for n in sorted(names):
    ok = os.path.isfile(os.path.join(ROOT, n.replace(BS, '/')))
    print(('  OK   ' if ok else '  MISS ') + n)
    missing += 0 if ok else 1

print()
print('关键资产检查:')
assets = [
    'ESP-Spot测试菜单.bat', 'doll-test-21.bat', 'doll-test-21.ps1', 'flash-assets.bat',
    'build-console.bat', 'build-lang-en.bat', 'tools/loadtest/prep-group.ps1',
    'deploy/export-local.ps1', 'deploy/sync-to-cloud.ps1', 'deploy/backup.sh',
    'xiaozhi-server/docker-compose.full.yml', 'xiaozhi-server/seed_agents.sql',
    'doll-voice/packs/santa-zh-assets.bin', 'doll-voice/voices.json', 'doll-voice/README.md',
    'doll-voice/make-bgm.ps1', 'doll-voice/fetch-bgm.ps1', 'doll-voice/check-echo.ps1',
    'doll-voice/make-voice-fx.py', 'doll-voice/show-pack.py', 'doll-voice/verify-packs.ps1',
    'xiaozhi-server/patches/voice_fx.json', 'xiaozhi-server/patches/aitoy_tts_fx.py',
    'xiaozhi-server/patches/REDACTED.py',
    'tools/serial-monitor.ps1', 'tools/free-serial-port.ps1', 'tools/ps1-bom-check.ps1',
    'tools/list-roles.ps1',
    '下一步任务_新增8角色_提示词.md',
    # 2026-09-26 深夜清理后根目录保留的 8 份 md
    '135套验收清单.md', 'ESP-Spot开发指南.md', 'ESP-Spot玩偶_交接文档_20260926.md',
    'ESP-Spot玩偶_云端迁移执行方案.md', 'ESP-Spot玩偶_服务器规模方案.md',
    'ESP-Spot玩偶_自建侧完整版说明.md', '音色与BGM定稿_20260926.md', '音频体积核算_20260926.md',
    'esp-spot/example/xiaozhi_wakeword_up/build-console-en/xiaozhi.bin',
]
for a in assets:
    ok = os.path.exists(os.path.join(ROOT, a))
    print(('  OK   ' if ok else '  MISS ') + a)
    missing += 0 if ok else 1

print()
print('结果：%s' % ('全部就位' if missing == 0 else ('有 %d 项缺失' % missing)))
