# -*- coding: utf-8 -*-
# Item-15 DRY RUN: copy the menu into _tmp, replace every real device action with echo,
# then run its item-15 child-window path and capture the output.
import sys

src = r'C:\AITOY\ESP-Spot测试菜单.bat'
dst = r'C:\AITOY\_tmp\_v1b_dryrun_menu.bat'
t = open(src, 'rb').read().decode('gbk')

steps = []

# 1) HERE: the copy lives in _tmp, so point the root back at C:\AITOY\
old = 'set HERE=%~dp0'
new = 'REM [DRY-RUN COPY - _tmp] the root is hard-wired so tools\\ and esp-spot\\ are found\r\nset HERE=C:\\AITOY\\'
assert t.count(old) == 1
t = t.replace(old, new)

# 2) never probe USB / the serial port
assert t.count('call :detect_port') >= 1
t = t.replace('call :detect_port', 'call :dryrun_port')
assert t.count('call :gate_protected_mac') >= 1
t = t.replace('call :gate_protected_mac', 'call :dryrun_gate')

# 3) firmware flash -> echo
old = 'call "%HERE%build-test-sens.bat" !LVTAG! flash !AITOY_PORT!'
new = 'echo   [DRY-RUN] 本来会跑: build-test-sens.bat !LVTAG! flash !AITOY_PORT!   ^(没有真烧^)'
assert t.count(old) == 1
t = t.replace(old, new)

# 4) assets pack + cloud binding -> echo
old = 'call "%HERE%flash-assets.bat" santa zh !AITOY_PORT!'
new = 'echo   [DRY-RUN] 本来会跑: flash-assets.bat santa zh !AITOY_PORT!   ^(没有真烧包、没动云端绑定^)'
assert t.count(old) == 1
t = t.replace(old, new)

# 5) identity card (reads the server DB) -> echo, keeping the for/f block structure intact
old = '''set "CARD="\r\nfor /f "usebackq tokens=1,* delims==" %%a in (`powershell -NoProfile -ExecutionPolicy Bypass -File "%HERE%tools\\doll-identity.ps1" -DollRole santa -DollLang zh`) do (\r\n    if /i "%%a"=="CARD" set "CARD=%%b"\r\n)'''
new = 'echo   [DRY-RUN] 本来会跑: tools\\doll-identity.ps1 -DollRole santa -DollLang zh  ^(没查数据库^)'
assert t.count(old) == 1, t.count(old)
t = t.replace(old, new)

# 6) pauses -> echo (a dry run must not wait for a key)
n_pause = t.count('\r\npause\r\n')
t = t.replace('\r\npause\r\n', '\r\necho   [DRY-RUN] 这里本来会 pause\r\n')
print('patched pauses:', n_pause)

# 7) the two stubs, appended at the end
t += '''
REM ===== [DRY-RUN COPY] stubs: no USB probing, no serial port, no board =====
:dryrun_port
set "AITOY_PORT="
set "AITOY_PDESC=(DRY-RUN: 不探测串口)"
exit /b 0

:dryrun_gate
echo   [DRY-RUN] 跳过受保护板探测（find-board-mac.ps1 会读 USB，干跑不碰）
exit /b 0
'''
t = t.replace('
', '
').replace('
', '
')   # the whole copy must be CRLF
d = t.encode('gbk')
d = d.replace(b'
', b'
')
open(dst, 'wb').write(d)
print('CRLF lines:', d.count(b'
'), 'bare LF:', d.count(b'
') - d.count(b'
'))
print('dry-run copy written:', dst)
