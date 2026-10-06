# -*- coding: utf-8 -*-
# Item-15 DRY RUN: copy the menu into _tmp, replace every real device action with echo,
# then (in a later step) run its item-15 child-window path and capture the output.
# NOTE: line endings are built from chr(13)/chr(10) so no escape mangling can happen.
import sys

CR = chr(13)
LF = chr(10)
CRLF = CR + LF

src = r'C:\AITOY\ESP-Spot测试菜单.bat'
dst = r'C:\AITOY\_tmp\_v1b_dryrun_menu.bat'
t = open(src, 'rb').read().decode('gbk')
t = t.replace(CRLF, LF)          # normalize to LF, re-expand at the end


def sub(old, new, expect=1):
    global t
    n = t.count(old)
    if expect is not None and n != expect:
        print('FAIL want %d got %d for %r' % (expect, n, old[:70]))
        sys.exit(1)
    t = t.replace(old, new)


# 1) HERE: the copy lives in _tmp, so point the root back at C:\AITOY\
sub('set HERE=%~dp0',
    'REM [DRY-RUN COPY in _tmp] the root is hard-wired so tools' + chr(92) + ' and esp-spot' + chr(92) + ' are found' + LF +
    'set HERE=C:' + chr(92) + 'AITOY' + chr(92))

# 2) never probe USB / the serial port, never read a board MAC
sub('call :detect_port', 'call :dryrun_port', expect=None)
sub('call :gate_protected_mac', 'call :dryrun_gate', expect=None)

# 3) firmware flash -> echo
sub('call "%HERE%build-test-sens.bat" !LVTAG! flash !AITOY_PORT!',
    'echo   [DRY-RUN] would run: build-test-sens.bat !LVTAG! flash !AITOY_PORT!  (nothing flashed)')

# 4) assets pack + cloud binding -> echo
sub('call "%HERE%flash-assets.bat" santa zh !AITOY_PORT!',
    'echo   [DRY-RUN] would run: flash-assets.bat santa zh !AITOY_PORT!  (no pack flashed, cloud untouched)')

# 5) identity card (reads the server DB) -> echo, keeping the for/f block structure intact
old5 = ('set "CARD="' + LF +
        'for /f "usebackq tokens=1,* delims==" %%a in (`powershell -NoProfile -ExecutionPolicy Bypass -File "%HERE%tools' + chr(92) + 'doll-identity.ps1" -DollRole santa -DollLang zh`) do (' + LF +
        '    if /i "%%a"=="CARD" set "CARD=%%b"' + LF +
        ')')
sub(old5, 'echo   [DRY-RUN] would run: tools' + chr(92) + 'doll-identity.ps1 -DollRole santa -DollLang zh  (no DB read)')

# 6) pauses -> echo (a dry run must not wait for a key)
n_pause = t.count(LF + 'pause' + LF)
t = t.replace(LF + 'pause' + LF, LF + 'echo   [DRY-RUN] pause would be here' + LF)
print('patched pauses:', n_pause)

# 7) the two stubs, appended at the end (no serial port, no USB, no board)
t += (LF +
      'REM ===== [DRY-RUN COPY] stubs: no USB probing, no serial port, no board =====' + LF +
      ':dryrun_port' + LF +
      'set "AITOY_PORT="' + LF +
      'set "AITOY_PDESC=(DRY-RUN: no serial probe)"' + LF +
      'exit /b 0' + LF +
      LF +
      ':dryrun_gate' + LF +
      'echo   [DRY-RUN] skipping the protected-board gate (find-board-mac.ps1 reads USB)' + LF +
      'exit /b 0' + LF)

d = t.replace(LF, CRLF).encode('gbk')
open(dst, 'wb').write(d)
print('dry-run copy written:', dst)
print('CRLF lines:', d.count(CRLF.encode()), 'bare LF:', d.count(LF.encode()) - d.count(CRLF.encode()))
