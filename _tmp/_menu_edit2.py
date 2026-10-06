# -*- coding: utf-8 -*-
# 第 15 项第 2/4 步：把保护闸刚认到的板子 MAC 显式传给 flash-assets.bat（第 4 个参数）
#   —— 云端那条 UPDATE 认的就是这个 MAC，显式传 = 不会绑到别的行上（认不到就自动识别）。
import sys

P = r'C:\AITOY\ESP-Spot测试菜单.bat'
raw = open(P, 'rb').read()
txt = raw.decode('gbk')

old_echo = ('echo   [2/4] 烧资源包 !PVROLE!-!PVLANG!    [3/4] 云端绑定 ag_!PVROLE!_!PVLANG!\r\n'
            'echo ------------------------------------------------------------\r\n'
            'call "%HERE%flash-assets.bat" !PVROLE! !PVLANG! !AITOY_PORT!\r\n')
new_echo = ('echo   [2/4] 烧资源包 !PVROLE!-!PVLANG!    [3/4] 云端绑定 ag_!PVROLE!_!PVLANG!\r\n'
            'echo         flash-assets.bat !PVROLE! !PVLANG! !AITOY_PORT! !GATE_MAC!\r\n'
            'echo         （第 4 个参数 = 保护闸刚认到的那块板子 !GATE_MAC! —— 绑定就改这一行）\r\n'
            'echo ------------------------------------------------------------\r\n'
            'REM  板子 MAC 显式传下去：第 3/4 步那条 UPDATE 认的是 !GATE_MAC!（保护闸刚认的），\r\n'
            'REM  不写就由 flash-assets.bat 自己再认一次 —— 两个都对，但显式等于把"改哪一行"钉死。\r\n'
            'call "%HERE%flash-assets.bat" !PVROLE! !PVLANG! !AITOY_PORT! !GATE_MAC!\r\n')

n = txt.count(old_echo)
if n != 1:
    print('FAIL: found %d occurrences (want 1)' % n)
    sys.exit(1)
txt = txt.replace(old_echo, new_echo)
out = txt.encode('gbk', 'strict')
open(P, 'wb').write(out)
print('OK  flash-assets-mac  replaced; %d -> %d bytes' % (len(raw), len(out)))
