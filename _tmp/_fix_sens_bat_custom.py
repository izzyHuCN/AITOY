# -*- coding: utf-8 -*-
"""build-test-sens.bat 小修：① 顶部清 CUSTOMCHK ② custom 块里 SDKCONF 用 !SDKCONF!（同一块内 set 的）"""
import io

P = r"C:\AITOY\build-test-sens.bat"
CR = "\r\n"
BS = "\\"
def L(s):
    return s.replace("\n", CR)

t = io.open(P, "r", encoding="gbk", newline="").read()
o = t

a = L("set XZ=C:" + BS + "AITOY" + BS + "esp-spot" + BS + "example" + BS + "xiaozhi_wakeword_up\n"
      "set LEVEL=%~1\n")
print("anchor1:", t.count(a))
assert t.count(a) == 1
t = t.replace(a, L("set XZ=C:" + BS + "AITOY" + BS + "esp-spot" + BS + "example" + BS + "xiaozhi_wakeword_up\n"
                   "set LEVEL=%~1\n"
                   'set "CUSTOMCHK="\n'))

a = L('    if not exist "%SDKCONF%" (\n'
      '        echo [ERROR] 自定义档的 sdkconfig 不在：%SDKCONF%\n')
print("anchor2:", t.count(a))
assert t.count(a) == 1
t = t.replace(a, L('    if not exist "!SDKCONF!" (\n'
                   '        echo [ERROR] 自定义档的 sdkconfig 不在：!SDKCONF!\n'))

assert t != o
io.open(P, "w", encoding="gbk", newline="").write(t)
b = io.open(P, "rb").read()
print("[ok] 修好；gbk ok:", bool(b.decode("gbk")), "crlf", b.count(b"\r\n"), "lf", b.count(b"\n"))
