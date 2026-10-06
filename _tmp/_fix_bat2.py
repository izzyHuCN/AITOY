# -*- coding: utf-8 -*-
# 修 build-test-profile.bat：第 10 列 bgm 改用 PowerShell 读（cmd 的 for /f 在 936 代码页
# 下会被中文备注的尾字节把 | 吃掉 —— 实测 %%j 是空的）。
P = r"C:\AITOY\build-test-profile.bat"
raw = open(P, "rb").read()
t = raw.decode("gbk").replace("\r\n", "\n")

def rep(old, new, cnt=1):
    global t
    c = t.count(old)
    assert c == cnt, "count=%d (want %d) for: %r" % (c, cnt, old[:90])
    t = t.replace(old, new)

# ---- 1) 解析循环回到 tokens=1-8（第 10 列不走这条路）----
rep('set "P_N=0"\n'
    'set "P_BGMX="\n'
    'REM  tokens 取到第 10 列：第 9 列 = 备注（不解析）、第 10 列 = bgm（可省，缺省 on）。\n'
    'for /f "usebackq tokens=1-10 delims=|" %%a in (`findstr /v /b /c:"#" "%PROFILES%"`) do (\n',
    'set "P_N=0"\n'
    'for /f "usebackq tokens=1-8 delims=|" %%a in (`findstr /v /b /c:"#" "%PROFILES%"`) do (\n')
rep('        set "P_IO14X=%%h"\n'
    '        set "P_BGMX=%%j"\n'
    '    )\n'
    ')\n',
    '        set "P_IO14X=%%h"\n'
    '    )\n'
    ')\n')

# ---- 2) 第 10 列改由 PowerShell 读 ----
ps = ("$l=(Get-Content -LiteralPath '%PROFILES%' -Encoding UTF8 | "
      "Where-Object { $_ -like '%PTAG%|*' } | Select-Object -First 1); "
      "$f=$l -split '\\|'; if ($f.Count -ge 10) { $f[-1].Trim() } else { 'on' }")
rep('REM 第 10 列 bgm（可省）：只有 on / off 两个取值；没写 = on（老行行为一个字节都不动）。\n'
    'set "P_BGM=!P_BGMX!"\n'
    'if not defined P_BGM set "P_BGM=on"\n'
    'set "P_BGMOK="\n',
    'REM ---- 第 10 列 bgm（可省，缺省 on）：**这一列只能用 PowerShell 读，不能用 for /f** ----\n'
    'REM  为什么（2026-10-02 实测）：本表是 UTF-8，而 cmd 的 for /f 按控制台代码页 936 解码。\n'
    'REM  备注里中文的 UTF-8 尾字节常常是 0x81~0xFE（= GBK 的前导字节），它会把紧跟其后的\n'
    'REM  分隔符 |（0x7C，正好是 GBK 的合法尾字节）当成双字节字的第二个字节**吃掉**：\n'
    'REM      cookie_r25|...|（音乐点待接线修好后启用）|off\n'
    'REM  在 for /f 眼里只有 9 列、%%j 是空的（第 10 列根本不存在）—— 接着猜就会把 off 当 on。\n'
    'REM  （同理，备注在 for /f 里本来就是乱码，所以它从来不参与解析。）\n'
    'REM  PowerShell 用 -Encoding UTF8 读同一份文件是准的，只取最后一列（on / off，纯 ASCII）。\n'
    'set "P_BGM="\n'
    'for /f "usebackq tokens=*" %%b in (`powershell -NoProfile -Command "' + ps + '"`) do set "P_BGM=%%b"\n'
    'if not defined P_BGM (\n'
    '    echo.\n'
    '    echo [ERROR] 读不出产品档 !P_TAG! 的第 10 列 bgm（powershell 那条路没回话）。\n'
    '    echo         这一列**不猜**：修好 PowerShell，或把 %PROFILES% 那一行写成 9 列（= on）。\n'
    '    exit /b 6\n'
    ')\n'
    'set "P_BGMOK="\n')

open(P, "wb").write(t.replace("\n", "\r\n").encode("gbk"))
print("OK wrote", P)
