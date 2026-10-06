# -*- coding: utf-8 -*-
# Build the item-15 DRY-RUN copy of the menu in one shot:
#   - root hard-wired so tools\ / esp-spot\ resolve from _tmp
#   - every real device action replaced by echo (flash / assets / identity / gate)
#   - no USB or serial probing at all (detect_port -> stub)
#   - the two interactive prompts answered by injection (this sandbox cannot feed
#     stdin to cmd's `set /p`), one menu pass only, and the Get-Date call skipped
#   - GBK + CRLF
import sys

CR = chr(13)
LF = chr(10)
CRLF = CR + LF
BS = chr(92)

src = r'C:\AITOY\ESP-Spot测试菜单.bat'
dst = r'C:\AITOY\_tmp\_v1b_dryrun_menu.bat'
t = open(src, 'rb').read().decode('gbk').replace(CRLF, LF)


def sub(old, new, expect=1):
    global t
    n = t.count(old)
    if expect is not None and n != expect:
        print('FAIL want %d got %d : %r' % (expect, n, old[:70]))
        sys.exit(1)
    t = t.replace(old, new)


sub('set HERE=%~dp0',
    'REM [DRY-RUN COPY in _tmp] root hard-wired so tools' + BS + ' and esp-spot' + BS + ' resolve' + LF +
    'set HERE=C:' + BS + 'AITOY' + BS)

sub('call :detect_port', 'call :dryrun_port', expect=None)
sub('call :gate_protected_mac', 'call :dryrun_gate', expect=None)

sub('call "%HERE%build-test-sens.bat" !LVTAG! flash !AITOY_PORT!',
    'echo   [DRY-RUN] would run: build-test-sens.bat !LVTAG! flash !AITOY_PORT!  (nothing flashed)')
sub('call "%HERE%flash-assets.bat" santa zh !AITOY_PORT!',
    'echo   [DRY-RUN] would run: flash-assets.bat santa zh !AITOY_PORT!  (no pack flashed, cloud untouched)')

old5 = ('set "CARD="' + LF +
        'for /f "usebackq tokens=1,* delims==" %%a in (`powershell -NoProfile -ExecutionPolicy Bypass -File "%HERE%tools' + BS + 'doll-identity.ps1" -DollRole santa -DollLang zh`) do (' + LF +
        '    if /i "%%a"=="CARD" set "CARD=%%b"' + LF + ')')
sub(old5, 'echo   [DRY-RUN] would run: tools' + BS + 'doll-identity.ps1 -DollRole santa -DollLang zh  (no DB read)')

# the child window -> in-process call, and stop after this one pass
sub('start "玩偶触摸测试 santa·zh 看这个窗口" cmd /c "%HERE%ESP-Spot测试菜单.bat shell_test_run"',
    'call "%~f0" shell_test_run')
sub('call "%~f0" shell_test_run' + LF + 'goto :menu',
    'call "%~f0" shell_test_run' + LF +
    'echo   [DRY-RUN] one pass only - exiting' + LF + 'exit /b 0')

# the two prompts: inject the answers (15 = item 15, empty = bare Enter)
sub('set /p choice=请输入数字后回车: ',
    'echo 请输入数字后回车: 15   [DRY-RUN: injected]' + LF + 'set "choice=15"')
sub('set /p LVSEL=请输入档位编号后回车（7/1/2/3/5/6，4=自定义，直接回车=7=v1b 定稿）: ',
    'echo 请输入档位编号后回车（7/1/2/3/5/6，4=自定义，直接回车=7=v1b 定稿）: (直接回车)   [DRY-RUN: injected]' + LF + 'set "LVSEL="')

# skip the Get-Date sub-call (process spawning is very slow under this sandbox)
sub('for /f "usebackq tokens=*" %%t in (`powershell -NoProfile -Command "Get-Date -Format \'yyyy-MM-dd HH:mm:ss\'"`) do >>"!LVFILE!" echo when=%%t',
    '>>"!LVFILE!" echo when=(dry-run: Get-Date skipped)', expect=None)

# no keypresses
n_pause = t.count(LF + 'pause' + LF)
t = t.replace(LF + 'pause' + LF, LF + 'echo   [DRY-RUN] pause would be here' + LF)

# stubs
t += (LF +
      'REM ===== [DRY-RUN COPY] stubs: no USB probing, no serial port, no board =====' + LF +
      ':dryrun_port_quiet' + LF +
      'set "AITOY_PORT="' + LF +
      'set "AITOY_PDESC=(DRY-RUN: no serial probe)"' + LF +
      'exit /b 0' + LF + LF +
      ':dryrun_port' + LF +
      'set "AITOY_PORT="' + LF +
      'set "AITOY_PDESC=(DRY-RUN: no serial probe)"' + LF +
      'exit /b 0' + LF + LF +
      ':dryrun_gate' + LF +
      'echo   [DRY-RUN] skipping the protected-board gate (find-board-mac.ps1 reads USB)' + LF +
      'exit /b 0' + LF)

d = t.replace(LF, CRLF).encode('gbk')
open(dst, 'wb').write(d)
print('dry-run copy rebuilt (pauses patched: %d)' % n_pause)
