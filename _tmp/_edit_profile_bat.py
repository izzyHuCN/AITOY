# -*- coding: utf-8 -*-
# 给 build-test-profile.bat 加 flash 这条路（GBK + CRLF 必须原样保留）
import io

p = r'C:\AITOY\build-test-profile.bat'
t = open(p, 'rb').read().decode('gbk')
lines = t.split('\r\n')


def must(cond, msg):
    if not cond:
        raise SystemExit('ASSERT FAIL: ' + msg)


# ---------- 1) 用法两行 ----------
must(lines[4] == r'REM      build-test-profile.bat santa            编 -^> build-santa\xiaozhi.bin', 'L4')
must(lines[5] == r'REM      build-test-profile.bat bear_teddy       编 -^> build-bear_teddy\xiaozhi.bin', 'L5')
lines[6:6] = [
    r'REM      build-test-profile.bat santa flash          编 + 烧（串口自动识别）',
    r'REM      build-test-profile.bat bear_teddy flash COMx 编 + 烧（显式指定串口）',
]

# 重新定位（插了两行，后面行号 +2）
idx_nodoc = None
for i, l in enumerate(lines):
    if l.startswith(r'REM  不烧录：本脚本里没有一行'):
        idx_nodoc = i
        break
must(idx_nodoc is not None, 'noburn')
must(lines[idx_nodoc + 1].startswith(r'REM  （或批量烧录台）'), 'noburn+1')
must(lines[idx_nodoc + 2] == 'REM', 'noburn+2')
must(lines[idx_nodoc + 3].startswith(r'REM  退出码：0 成功'), 'exit0')
must(lines[idx_nodoc + 4].startswith(r'REM          在 touch-levels.txt'), 'exit1')
must(lines[idx_nodoc + 5].startswith(r'REM          / 7 产品 tag 不合法'), 'exit2')

repl = [
    r'REM  不带 flash = 只编译（一个字都不烧）。要烧就加 flash [COMx]：',
    r'REM  烧录这一步用项目现成的 idf.py（与 build-test-sens.bat 同一套写法，不自造 esptool',
    r'REM  命令行），并且**只在 flash 这条路**上查旧测试板保护闸：',
    r'REM    受保护 MAC = d0:cf:13:31:64:4c（用户插回来继续测的那块旧测试板）',
    r'REM    认不出板子 MAC -> 拒绝（绝不猜是哪一块）；是受保护那块 -> 拒绝。',
    r'REM    确实要动它：先 set "AITOY_ALLOW_PROTECTED=1" 再跑（显式点名才放行）。',
    r'REM  本脚本绝不 erase-flash：只覆盖 app 分区，设备里的配网与 NVS 原样留着。',
    r'REM',
    r'REM  退出码：0 成功 / 1 编译失败 / 2 自检没过 / 3 串口认不到（不烧）',
    r'REM          / 4 认不出板子 MAC（不烧）/ 5 受保护的那块旧测试板（不烧）',
    r'REM          / 6 产品档数据不对（不在表里 / 档位 tag 在 touch-levels.txt 里找不到 /',
    r'REM          引脚取值不认识 / 四个引脚全是 default）',
    r'REM          / 7 产品 tag 不合法（没给参数）',
]
lines[idx_nodoc:idx_nodoc + 6] = repl

# ---------- 2) 保护闸：插在 MAPSTR 之后、探针之前 ----------
idx_map = None
for i, l in enumerate(lines):
    if l.startswith('set "MAPSTR=touch pads ready (profile):'):
        idx_map = i
        break
must(idx_map is not None, 'MAPSTR')
must(lines[idx_map + 2].startswith(r'REM ---- 探针：'), 'probe after MAPSTR')

gate = [
    '',
    r'REM ---- 旧测试板保护闸：只在 flash 这条路查（纯编译不查，省一次 USB 探测）----',
    r'if /i not "%~2"=="flash" goto :gate_done',
    r'set "PROTECTED_MAC=d0:cf:13:31:64:4c"',
    r'set "GATE_MAC="',
    r'for /f "usebackq tokens=*" %%m in (`powershell -NoProfile -ExecutionPolicy Bypass -File "C:\AITOY\tools\find-board-mac.ps1"`) do set "GATE_MAC=%%m"',
    r'if not defined GATE_MAC (',
    r'    echo.',
    r'    echo [拒绝] 认不出这块板子的 MAC —— 按用户要求不烧【绝不猜是哪一块】。',
    r'    echo        上面那行提示说了原因与下一步（USB 插好 / 不是纯充电线 / 同时只插一块板）；',
    r'    echo        也可以先跑 测试菜单第 13 项 -^> 1 端口体检 看一眼。',
    r'    exit /b 4',
    r')',
    r'if /i not "!GATE_MAC!"=="!PROTECTED_MAC!" goto :gate_ok',
    r'if /i "%AITOY_ALLOW_PROTECTED: =%"=="1" (',
    r'    echo [提示] AITOY_ALLOW_PROTECTED=1：按你的要求动受保护的那块旧测试板 !PROTECTED_MAC!',
    r'    goto :gate_done',
    r')',
    r'echo.',
    r'echo [拒绝] 当前插着的是你的**旧测试板**（!PROTECTED_MAC!）—— 按你的要求不烧、不改。',
    r'echo        这块是你插回来继续测的那台；烧产品档固件会把它的固件覆盖掉。',
    r'echo        要测别的板子：拔掉它，插上要测的那块，重跑本项。',
    r'echo        确实要动它：先 set "AITOY_ALLOW_PROTECTED=1" 再跑本脚本（显式点名才放行）。',
    r'exit /b 5',
    r':gate_ok',
    r'echo   保护闸：当前板子 MAC = !GATE_MAC!（不是受保护那块 !PROTECTED_MAC!）—— 可以继续',
    r':gate_done',
]
lines[idx_map + 1:idx_map + 1] = gate

open(p, 'wb').write(('\r\n'.join(lines)).encode('gbk'))
print('phase1+2 OK, lines =', len(lines))
