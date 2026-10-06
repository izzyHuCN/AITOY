# -*- coding: utf-8 -*-
# 向 人设最终版.csv 追加 cookie_r25 那行（按字节追加，保持 UTF-8 BOM + CRLF）
import hashlib, shutil

P = r"C:\AITOY\人设最终版.csv"
data = open(P, "rb").read()
print("sha256 before:", hashlib.sha256(data).hexdigest(), "size:", len(data))
assert data[:3] == b"\xef\xbb\xbf", "BOM missing"
assert data.endswith(b"\r\n"), "does not end with CRLF"
assert b"cookie_r25" not in data, "cookie_r25 already present"

shutil.copy2(P, r"C:\AITOY\_tmp\人设最终版.csv.before-append")

row = ("cookie_r25,zh,是,批量烧录对账.csv,2026-10-02,"
       "圣诞饼干·姜饼人款·中文（真机验收通过；用户真机确认：四触点=肚子/头/帽子/脚、唤醒/音乐/云对话均 OK）"
       "｜无 touch-test-verify 记录，依据=批量烧录对账.csv 2026-10-02 12:14:48 行（MAC d0:cf:13:31:63:d4）")
# 防护：整行必须恰好 5 个半角逗号（6 列），备注里只能是全角标点
assert row.count(",") == 5, "unexpected ASCII commas: %d" % row.count(",")
new = data + row.encode("utf-8") + b"\r\n"
open(P, "wb").write(new)
print("sha256 after :", hashlib.sha256(new).hexdigest(), "size:", len(new))
print("appended row bytes:", len(row.encode("utf-8")) + 2)
