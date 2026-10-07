# -*- coding: utf-8 -*-
"""B8 / G8：把菜单里两个"指向不存在的脚本"的入口接到真实命令上。

原文：
  L162  if "%choice%"=="8"  ... "%HERE%start-server.bat"        ← 文件不存在，点了必失败
  L1150 start "触摸读数" ... "%HERE%run-test.bat 55 %HERE%esp-spot\\example\\simple_touch"  ← 同上
  L1116 REM  ... 读数固件仍是 run-test.bat 55 ...                ← 注释里的旧引用
真实入口（盘上都有，且用法在本文件里写过）：
  · 自建服务器：cd xiaozhi-server && docker compose -f docker-compose.full.yml up -d
  · 读数固件  ：flash-idf55.bat <项目目录> [COM] 然后 monitor-idf55.bat <项目目录> [COM]

按 GBK + CRLF 原地替换，断言每条命中恰好 1 处；写完回读复核（字节数变化应正好等于替换的长度差）。
"""
import io
import sys

sys.stdout.reconfigure(encoding="utf-8", errors="replace")

P = r"C:\AITOY\ESP-Spot测试菜单.bat"
OLD_ITEM8 = 'if "%choice%"=="8" start "启动自建服务器" cmd /c "%HERE%start-server.bat"'
NEW_ITEM8 = ('if "%choice%"=="8" start "启动自建服务器" cmd /c "cd /d %HERE%xiaozhi-server '
             '&& docker compose -f docker-compose.full.yml up -d '
             '&& docker compose -f docker-compose.full.yml ps & echo. & pause"')

OLD_READ = 'start "触摸读数" cmd /c "%HERE%run-test.bat 55 %HERE%esp-spot\\example\\simple_touch"'
NEW_READ = ('start "触摸读数" cmd /c "%HERE%flash-idf55.bat %HERE%esp-spot\\example\\simple_touch !AITOY_PORT! '
            '&& %HERE%monitor-idf55.bat %HERE%esp-spot\\example\\simple_touch !AITOY_PORT! & echo. & pause"')

OLD_COMMENT = "REM  读数固件仍是 run-test.bat 55 esp-spot\\example\\simple_touch（一个字没换）。"
NEW_COMMENT = ("REM  读数固件的入口 = flash-idf55.bat + monitor-idf55.bat（两个现成包装器，端口自动识别）；\r\n"
               "REM  以前这里写的 run-test.bat 全盘都不存在 —— 2026-10-07 B8/G8 改掉。")

raw = open(P, "rb").read()
text = raw.decode("gbk")
assert "\r\n" in text

pairs = [(OLD_ITEM8, NEW_ITEM8), (OLD_READ, NEW_READ), (OLD_COMMENT, NEW_COMMENT)]
for old, new in pairs:
    n = text.count(old)
    if n != 1:
        print("[FAIL] 命中 %d 处（期望 1）：%r" % (n, old[:70]))
        raise SystemExit(1)

for old, new in pairs:
    text = text.replace(old, new)

data = text.encode("gbk")
open(P, "wb").write(data)
back = open(P, "rb").read().decode("gbk")
print("字节 %d -> %d（差 %+d）" % (len(raw), len(data), len(data) - len(raw)))
print("CRLF-only :", back.count("\r\n") == back.count("\n"), " LF-solo :", back.count("\n") - back.count("\r\n"))
for probe in ("start-server.bat", "run-test.bat"):
    print("  残留 %-18s x%d" % (probe, back.count(probe)))
for line in back.split("\r\n"):
    if '"choice%"=="8"' in line or "触摸读数" in line and "start" in line:
        print("  回读: " + line.strip()[:150])
