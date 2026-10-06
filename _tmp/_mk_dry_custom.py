# -*- coding: utf-8 -*-
"""把菜单里的 :level_row / :level_load / :level_pick / :level_custom **原样**抽出来，
   拼一个能被管道喂输入的干跑壳子（_tmp\\_dry_custom.bat）——
   这样"模拟输入 0.05"跑的就是菜单第 15 项那份真代码，不是另写一份。"""
import io

MENU = r"C:\AITOY\ESP-Spot测试菜单.bat"
OUT = r"C:\AITOY\_tmp\_dry_custom.bat"
CR = "\r\n"

ls = io.open(MENU, "r", encoding="gbk", newline="").read().split(CR)
i = ls.index(":level_row")                       # 抽取起点（按 tag/编号取档的函数）
j = ls.index(":level_custom")                    # 自定义档块
k = j
while ls[k].strip() != "exit /b 0":              # 一直取到 :level_custom 的结尾
    k += 1
block = ls[i:k+1]
print("抽取菜单第 %d ~ %d 行（%d 行，原样）" % (i+1, k+1, len(block)))
assert any(":level_pick" == x for x in block), "没抽到 :level_pick"
assert any(":level_custom" == x for x in block), "没抽到 :level_custom"

head = [
    "@echo off",
    "REM  自动生成：ESP-Spot测试菜单.bat 的 :level_row/:level_load/:level_pick/:level_custom 原样拷贝。",
    "REM  只为干跑第 15 项 4 号「自定义阈值」那条路（管道喂输入，见 _tmp\\_run_custom_dry.sh）。",
    "setlocal enabledelayedexpansion",
    'set "HERE=C:\\AITOY\\"',
    "goto :level_pick",
    "",
]
tail = ["", ":dry_done", "echo.", "echo [dry] 干跑壳子结束", "exit /b 0"]

io.open(OUT, "w", encoding="gbk", newline="").write(CR.join(head + block + tail) + CR)
print("写出", OUT)
# 自证：抽出来的块与菜单里的那段逐字节一致
mine = io.open(OUT, "r", encoding="gbk", newline="").read().split(CR)
assert mine[len(head):len(head)+len(block)] == block, "抽取块与菜单不一致！"
print("自证 OK：抽出来的 %d 行与菜单里那一段逐行一致（第 %d~%d 行）" % (len(block), i+1, k+1))
