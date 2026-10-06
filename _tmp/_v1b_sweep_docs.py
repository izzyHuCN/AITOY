# -*- coding: utf-8 -*-
# Consistency sweep: mention the v1b firmware type in the two batch-burn docs and mark
# section 8 of the tuning doc as historical (section 9 is the current settlement).
import sys

CR = chr(13)
LF = chr(10)
CRLF = CR + LF


def patch(path, pairs, encoding, newline_crlf):
    raw = open(path, 'rb').read()
    bom = raw[:3] == b'\xef\xbb\xbf'
    t = raw.decode(encoding)
    for i, (a, b) in enumerate(pairs, 1):
        if newline_crlf:
            a, b = a.replace(LF, CRLF), b.replace(LF, CRLF)
        n = t.count(a)
        if n != 1:
            print('FAIL %s pair %d count=%d' % (path, i, n))
            sys.exit(1)
        t = t.replace(a, b)
    tok = tuple(tok for tok in [encoding] if True)
    data = t.encode(encoding)
    open(path, 'wb').write((b'\xef\xbb\xbf' if bom else b'') + data)
    print('patched %s (bom kept: %s)' % (path, bom))


# --- 1) the plan CSV's comment block (UTF-8 BOM, CRLF) ---
patch(r'C:\AITOY\批量烧录计划.csv', [(
"""#    固件类型    生产中文 / 生产英文 / 测试触摸 / 测试灵敏度v1 / 测试灵敏度base / 测试灵敏度v2 /
#                测试灵敏度v2s / 测试灵敏度2 / 测试灵敏度3 / 测试灵敏度4""",
"""#    固件类型    生产中文 / 生产英文 / 测试触摸 / 测试灵敏度v1b / 测试灵敏度v1 / 测试灵敏度base /
#                测试灵敏度v2 / 测试灵敏度v2s / 测试灵敏度2 / 测试灵敏度3 / 测试灵敏度4"""), (
"""#                测试灵敏度v1 = build-test-sens.bat v1 flash（0.050 + 摇晃轻微降敏，**本次主推**；
#                           编在 build-test-v1，2026-09-29 晚"每项只动一小步"那一档）""",
"""#                测试灵敏度v1b = build-test-sens.bat v1b flash（**2026-09-29 深夜定稿档**：
#                           触摸 0.050 + 摇晃只比原始低一点点 + 播放音量 100；编在 build-test-v1b，
#                           也是测试菜单第 15 项的默认档）
#                测试灵敏度v1 = build-test-sens.bat v1 flash（0.050 + 摇晃轻微降敏，上一版；
#                           编在 build-test-v1，留作对照）""")], 'utf-8', True)

# --- 2) the batch-burn how-to (UTF-8 BOM + CRLF) ---
patch(r'C:\AITOY\批量烧录_怎么用.md', [(
"""| `测试灵敏度v1` | `build-test-sens.bat v1 flash <口>` | 中文 | 触摸阈值 0.050 + 摇晃轻微降敏（**本次主推**，2026-09-29 晚） |""",
"""| `测试灵敏度v1b` | `build-test-sens.bat v1b flash <口>` | 中文 | 触摸 0.050 + 摇晃只比原始低一点点 + 播放音量 100（**2026-09-29 深夜定稿**，菜单第 15 项默认档） |
| `测试灵敏度v1` | `build-test-sens.bat v1 flash <口>` | 中文 | 触摸阈值 0.050 + 摇晃轻微降敏（上一版，留作对照） |""")], 'utf-8', True)

# --- 3) the tuning doc: section 8 is history, section 9 is current (UTF-8 no BOM, LF) ---
patch(r'C:\AITOY\触摸灵敏度调试.md', [(
"""## 8. 真机反馈后的调整（2026-09-29 下午：统一提敏 + 摇晃降敏）""",
"""## 8. 真机反馈后的调整（2026-09-29 下午：统一提敏 + 摇晃降敏）

> **本节是历史记录**（那一轮的 v2/v2s 后来被真机否掉，v1 的"回车 = 2 = v2 / 默认 v1"等写法也已过时）。
> **当前口径看第 9 节**：定稿档 v1b、菜单第 15 项回车即选它、音量第 1 层拉满到 100。""")], 'utf-8', False)
