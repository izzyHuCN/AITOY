# -*- coding: utf-8 -*-
"""把第 4 层（playing-guard）同步进 build-test-profile.bat（GBK + CRLF，逐字节替换）。

只动这几处（全部 GBK 字节级，ASCII 串原样）：
  1) FILTER_TAG 期望串（2 处）加 ", playing-guard"
  2) 顶部说明里被折行的整行串（REM 注释，1 处）
  3) 自检 8 里新增一条：bin 里必须有 ", playing-guard"（第 4 层的证据）
  4) "三层" -> "四层"（6 处，全部是对过滤的描述）+ 用法行补第 4 层一句话
断言每处命中次数，命中数不对就整体放弃（不写文件）。
"""
import sys

P = r"C:\AITOY\build-test-profile.bat"
raw = open(P, "rb").read()
c = raw.decode("gbk")
orig = c

def rep(old, new, want):
    global c
    n = c.count(old)
    assert n == want, "命中 %d 次（期望 %d）：%r" % (n, want, old[:80])
    c = c.replace(old, new)
    print("  ok x%d  %s" % (n, old[:72]))

TAG = 'touch filter: on (blank 300ms, debounce 3, cooldown 500ms, burst 250ms)'

# 1) 期望串两处（set FILTER_TAG= 与汇总 echo）
rep(TAG, TAG + ', playing-guard', 2)

# 2) 顶部说明里折成两行的那句（REM 注释）
rep('"touch filter: on (blank 300ms, debounce 3, cooldown 500ms,\r\nREM       burst 250ms)"',
    '"touch filter: on (blank 300ms, debounce 3, cooldown 500ms,\r\nREM       burst 250ms, playing-guard)"', 1)

# 3) 自检 8：on 分支加一条独立的 ", playing-guard" 检查（防第 4 层被静默摘掉）
old_sc8 = ('    findstr /m /c:"!FILTER_TAG!" "%BUILDDIR%\\xiaozhi.bin" >nul\r\n'
           '    if errorlevel 1 goto :sc8_fail\r\n'
           '    echo        OK: 过滤已编进去（filter=on）')
new_sc8 = ('    findstr /m /c:"!FILTER_TAG!" "%BUILDDIR%\\xiaozhi.bin" >nul\r\n'
           '    if errorlevel 1 goto :sc8_fail\r\n'
           '    findstr /m /c:", playing-guard" "%BUILDDIR%\\xiaozhi.bin" >nul\r\n'
           '    if errorlevel 1 goto :sc8_fail\r\n'
           '    echo        OK: 过滤已编进去（filter=on）')
rep(old_sc8, new_sc8, 1)

# 4) 自检 8 的注释里说明这条新检查
rep('REM             （整行字面量，与 config.h 的 DOLL_TOUCH_FILTER_TAG 一字不差）。',
    'REM             （整行字面量，与 config.h 的 DOLL_TOUCH_FILTER_TAG 一字不差）；\r\n'
    'REM             再单独查一次 ", playing-guard"（第 4 层：播放期屏蔽；防它被静默摘掉）。', 1)

# 5) sc8 标题行与其余 "三层" -> "四层"（6 处）
rep('触摸过滤（三层，本档第 11 列 filter=', '触摸过滤（四层，本档第 11 列 filter=', 1)
rep('on = 编三层过滤,', 'on = 编四层过滤,', 1)
rep('echo === 触摸过滤（三层）：本档 filter=!P_FILTER! ===',
    'echo === 触摸过滤（四层）：本档 filter=!P_FILTER! ===', 1)
rep('见 config.h 的"触摸过滤（三层）"', '见 config.h 的"触摸过滤（四层）"', 1)
rep('只能是 on（打开三层触摸过滤，sdkconfig 写 FILTER=y + DEBOUNCE=3）/',
    '只能是 on（打开四层触摸过滤，sdkconfig 写 FILTER=y + DEBOUNCE=3）/', 1)
rep('on = 三层触摸过滤（电源瞬变消隐 / 连续 3 次',
    'on = 四层触摸过滤（电源瞬变消隐 / 连续 3 次', 1)

# 6) 用法行补一句第 4 层
rep('采样才算按下 / 每触点冷却 500ms + 250ms 内两个不同 pad 判噪声），',
    '采样才算按下 / 每触点冷却 500ms + 250ms 内两个不同 pad 判噪声 /\r\n'
    '        本地 clip 播放期间屏蔽触摸（讲完再听）），', 1)

# 保底：不许再有 "三层"
assert c.count('三层') == 0, "还有残留的 三层"
assert c.count(TAG + ', playing-guard') >= 2
open(P, "wb").write(c.encode("gbk"))
print("written:", P, "| +%d bytes" % (len(c.encode("gbk")) - len(raw)))
