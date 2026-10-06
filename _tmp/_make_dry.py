# -*- coding: utf-8 -*-
# 干跑副本生成器（v2）：把"真烧录/真认板/真开串口/交互输入"换掉，其余原样（GBK + CRLF）。
#   产物：C:\AITOY\_tmp\_dry_menu.bat   （跑完由调用方删除）
#   驱动方式（不靠 stdin —— cmd 的 set /p 在非控制台 stdin 上会把整段输入吞进一个变量）：
#     AITOY_DRY_PROFILE=bear_teddy|空   （空 = 模拟"直接回车" -> santa 定稿档）
#     AITOY_DRY_LEVEL=7|空              （空 = 模拟"直接回车" -> 7 = v1b 定稿档）
#     AITOY_DRY_MAC=d0:cf:13:31:64:f4   （保护闸桩：假装插着这块板）
import sys

SRC = r'C:\AITOY\ESP-Spot测试菜单.bat'
DST = r'C:\AITOY\_tmp\_dry_menu.bat'
raw = open(SRC, 'rb').read()
t = raw.decode('gbk')

reps = []
reps.append(('set HERE=%~dp0', 'set HERE=C:\\AITOY\\'))
reps.append((
    'for /f "usebackq tokens=*" %%p in (`powershell -NoProfile -ExecutionPolicy Bypass -File "%HERE%tools\\find-com-port.ps1"`) do set "AITOY_PORT=%%p"',
    'set "AITOY_PORT=COM9"'))
reps.append((
    'for /f "usebackq tokens=*" %%p in (`powershell -NoProfile -ExecutionPolicy Bypass -File "%HERE%tools\\find-com-port.ps1" 2^>nul`) do set "AITOY_PORT=%%p"',
    'set "AITOY_PORT=COM9"'))
reps.append((
    'for /f "usebackq tokens=*" %%m in (`powershell -NoProfile -ExecutionPolicy Bypass -File "%HERE%tools\\find-board-mac.ps1"`) do set "GATE_MAC=%%m"',
    'set "GATE_MAC=%AITOY_DRY_MAC%"'))
reps.append((
    'call "%HERE%build-test-profile.bat" !PVTAG! flash !AITOY_PORT!',
    'echo        [DRY-RUN] build-test-profile.bat !PVTAG! flash !AITOY_PORT!    ^(干跑：这一行不执行^)'))
reps.append((
    'call "%HERE%flash-assets.bat" !PVROLE! !PVLANG! !AITOY_PORT! !GATE_MAC!',
    'echo        [DRY-RUN] flash-assets.bat !PVROLE! !PVLANG! !AITOY_PORT! !GATE_MAC!    ^(干跑：这一行不执行^)'))
reps.append((
    'for /f "usebackq tokens=1,* delims==" %%a in (`powershell -NoProfile -ExecutionPolicy Bypass -File "%HERE%tools\\doll-identity.ps1" -DollRole !PVROLE! -DollLang !PVLANG!`) do (',
    'for /f "usebackq tokens=1,* delims==" %%a in ("CARD=DRY-RUN") do ('))
reps.append((
    'powershell -NoProfile -ExecutionPolicy Bypass -File "%HERE%tools\\touch-test-verify.ps1" !TVARG!',
    'echo        [DRY-RUN] powershell -File tools\\touch-test-verify.ps1 !TVARG!    ^(干跑：绝不打开串口^)'))
reps.append((
    'start "玩偶触摸测试（按产品档）看这个窗口" cmd /c "%HERE%ESP-Spot测试菜单.bat shell_test_run"',
    'call "C:\\AITOY\\_tmp\\_dry_menu.bat" shell_test_run'))
reps.append((
    'start "玩偶触摸测试 自动验收 看这个窗口" cmd /c "%HERE%ESP-Spot测试菜单.bat touch_verify_run"',
    'call "C:\\AITOY\\_tmp\\_dry_menu.bat" touch_verify_run'))
# 交互输入 -> 环境变量（空 = 模拟直接回车，走默认档）
reps.append((
    'set /p PVTAGIN=请输入产品档名后回车（直接回车=santa 定稿档）: ',
    'echo   [DRY-RUN] 产品档输入（模拟键入）= "%AITOY_DRY_PROFILE%"\r\nset "PVTAGIN=%AITOY_DRY_PROFILE%"'))
reps.append((
    'set /p choice=请输入数字后回车: ',
    'echo   [DRY-RUN] 菜单项输入（模拟键入）= "%AITOY_DRY_ITEM%"\r\nset "choice=%AITOY_DRY_ITEM%"'))
reps.append((
    'set /p LVSEL=请输入档位编号后回车（7/1/2/3/5/6，4=自定义，直接回车=7=v1b 定稿）: ',
    'echo   [DRY-RUN] 档位输入（模拟键入）= "%AITOY_DRY_LEVEL%"\r\nset "LVSEL=%AITOY_DRY_LEVEL%"'))
reps.append(('pause', 'echo   [DRY-RUN] pause 跳过'))
reps.append(('goto :menu', 'goto :dry_end'))

for i, (old, new) in enumerate(reps):
    n = t.count(old)
    if n < 1:
        print('FAIL  patch %d: pattern not found: %r' % (i, old[:70]))
        sys.exit(1)
    t = t.replace(old, new)
    print('ok    patch %-2d: %d occurrence(s)' % (i, n))

t += ('\r\n:dry_end\r\necho.\r\necho [DRY-RUN] 干跑结束：没有编译、没有烧录、没有碰串口、没有改云端。\r\nexit /b 0\r\n')
open(DST, 'wb').write(t.encode('gbk', 'strict'))
print('written: %s (%d bytes)' % (DST, len(t.encode('gbk'))))
