# -*- coding: utf-8 -*-
# 批量烧录对账.csv 追加一行（UTF-8 带 BOM + CRLF，原样保持）
P = r"C:\AITOY\批量烧录对账.csv"
raw = open(P, "rb").read()
assert raw[:3] == b"\xef\xbb\xbf", "expected BOM"
body = raw[3:].decode("utf-8")
assert body.count("\n") == body.count("\r\n"), "expected pure CRLF"
row = ("2026-10-02 19:38:03,d0:cf:13:31:63:d4,cookie_r25,zh,产品档cookie_r25(bgm=off),OK,OK,OK,"
       "音乐点已关（IO7 第 5 个 pad 编译掉）：修自触发与打断；静止 210 秒 touch: bgm pad=0 / play bgm=0"
       " ｜ 残余：codec 断电瞬变仍每 ~19 秒误触 IO3 肚子（改前那口气落在 IO7）"
       " ｜ 日志=C:\\AITOY\\_tmp\\cookie-nobgm.log")
assert not body.endswith("\r\n") is False
body = body.rstrip("\r\n") + "\r\n" + row + "\r\n"
open(P, "wb").write(b"\xef\xbb\xbf" + body.encode("utf-8"))
print("OK appended. now:")
for ln in open(P, "rb").read()[3:].decode("utf-8").split("\r\n"):
    if ln.strip():
        print(" ", ln)
