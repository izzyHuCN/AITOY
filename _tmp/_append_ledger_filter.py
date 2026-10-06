# -*- coding: utf-8 -*-
# 批量烧录对账.csv 追加一行（UTF-8 带 BOM + CRLF，原样保持）
P = r"C:\AITOY\批量烧录对账.csv"
raw = open(P, "rb").read()
assert raw[:3] == b"\xef\xbb\xbf", "expected BOM"
body = raw[3:].decode("utf-8")
assert body.count("\n") == body.count("\r\n"), "expected pure CRLF"
row = ("2026-10-02 21:25:10,d0:cf:13:31:63:d4,cookie_r25,zh,产品档cookie_r25(filter=on),OK,OK,OK,"
       "触摸过滤三层（电源瞬变消隐 300ms / 连续 3 采样才算按下 / 每触点冷却 500ms + 250ms 内两个不同 pad 判噪声）；"
       "静止 325 秒 touch: 事件=0（改前每 ~19 秒一次，90 秒 4 次 / 120 秒 6 次）"
       " ｜ 四个老档 santa/bear_teddy/elf/cookie_r25_bgm 的 bin 与改前基线只在 构建时间戳+ELF-SHA+镜像校验/摘要 上不同"
       "（masked 逐字节相同，outside-volatile=0）"
       " ｜ 绑定回读 ag_cookie_r25_zh / 资源包 16/16 clips + 3 bgm"
       " ｜ 日志=C:\\AITOY\\_tmp\\cookie-filter-static-330s.log")
body = body.rstrip("\r\n") + "\r\n" + row + "\r\n"
open(P, "wb").write(b"\xef\xbb\xbf" + body.encode("utf-8"))
print("OK appended. now:")
for ln in open(P, "rb").read()[3:].decode("utf-8").split("\r\n"):
    if ln.strip():
        print(" ", ln[:220])
