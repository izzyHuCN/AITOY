# -*- coding: utf-8 -*-
"""Do not swallow stderr when the user passed an explicit -Mac (bad value -> show the hint)."""
P = r"C:\AITOY\flash-assets.bat"
CRLF, LF = "\r\n", "\n"
d = open(P, "rb").read().decode("gbk")
assert d.count(CRLF) == d.count(LF)
d = d.replace(CRLF, LF)

old = ('    for /f "usebackq tokens=*" %%m in (`powershell -NoProfile -ExecutionPolicy Bypass '
       '-File "C:\\AITOY\\tools\\find-board-mac.ps1" -Mac %WANTMAC% 2^>nul`) do set DEVICE_MAC=%%m')
new = ('    REM 显式给的 MAC 不吞 stderr：给错了要让探测脚本自己把那句中文校验提示打出来\n'
       '    for /f "usebackq tokens=*" %%m in (`powershell -NoProfile -ExecutionPolicy Bypass '
       '-File "C:\\AITOY\\tools\\find-board-mac.ps1" -Mac %WANTMAC%`) do set DEVICE_MAC=%%m')
assert d.count(old) == 1, "hits=%d" % d.count(old)
d = d.replace(old, new, 1)

open(P, "wb").write(d.replace(LF, CRLF).encode("gbk"))
print("OK: resolve_mac explicit-MAC stderr left visible")
