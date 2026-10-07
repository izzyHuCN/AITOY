# -*- coding: utf-8 -*-
"""给 C:\\AITOY\\ESP-Spot测试菜单.bat 加第 18 项：打断优先级验收（B4）。

.bat 是 GBK + CRLF：必须按同一编码写回，且只允许最小差异（断言锚点唯一）。
"""
import io
import re
import sys

sys.stdout.reconfigure(encoding="utf-8", errors="replace")

P = r"C:\AITOY\ESP-Spot测试菜单.bat"
t = io.open(P, "r", encoding="gbk", newline="").read()
before_bytes = len(t.encode("gbk"))
before_lines = t.count("\r\n")

HELP_ANCHOR = 'echo   17. 一键烧录'
DISPATCH_ANCHOR = 'if "%choice%"=="17" goto :auto_flash'
HELP_NEW = ("echo   18. 打断优先级验收            "
            "（云端对话 > 触摸词 > BGM：抓 150 秒串口日志，按提示做 4 步手测；"
            "需先用第 15/17 项烧上 B4 固件）")
DISPATCH_NEW = ('if "%choice%"=="18" start "打断优先级验收" cmd /c '
                '"powershell -NoProfile -ExecutionPolicy Bypass -File %HERE%tools\\test-priority.ps1 '
                '& echo. & pause"')

# 已有 18 项就不动（幂等）
if DISPATCH_ANCHOR.replace('"17"', '"18"') in t:
    print("[skip] 第 18 项已经在菜单里了")
    raise SystemExit(0)

hits_help = [i for i, ln in enumerate(t.split("\r\n")) if ln.startswith(HELP_ANCHOR)]
hits_disp = [i for i, ln in enumerate(t.split("\r\n")) if ln.strip() == DISPATCH_ANCHOR]
assert len(hits_help) == 1, f"帮助行锚点命中 {len(hits_help)} 次（必须唯一）"
assert len(hits_disp) == 1, f"分发行锚点命中 {len(hits_disp)} 次（必须唯一）"

lines = t.split("\r\n")
lines.insert(hits_disp[0] + 1, DISPATCH_NEW)      # 先插后面的，行号不串
lines.insert(hits_help[0] + 1, HELP_NEW)
out = "\r\n".join(lines)

io.open(P, "w", encoding="gbk", newline="").write(out)

t2 = io.open(P, "r", encoding="gbk", newline="").read()
print(f"字节 {before_bytes} -> {len(t2.encode('gbk'))}")
print(f"行数 {before_lines} -> {t2.count(chr(13) + chr(10))}（+2 预期）")
print(f"CRLF 检查：LF-solo = {t2.count(chr(10)) - t2.count(chr(13) + chr(10))}（必须 0）")
for ln in t2.split("\r\n"):
    if "18. 打断优先级" in ln or '"18"' in ln:
        print("  " + ln)
print()
print("=== 可能写死项数的地方（人工确认）===")
for i, ln in enumerate(t2.split("\r\n"), 1):
    if re.search(r"共\s*\d+\s*项|总共\s*\d+|菜单.{0,6}\d+\s*项", ln):
        print(f"{i:5d} | {ln.strip()}")
