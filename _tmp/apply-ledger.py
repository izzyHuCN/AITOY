# -*- coding: utf-8 -*-
# 一次性台账脚本（只改两处）：
#   1) 批量烧录计划.csv：cookie_r25 的占位注释行 -> 活动行（填真 MAC）
#   2) 批量烧录对账.csv：追加本次烧录的一行
# 全程按字节改，保持 BOM 数量与行尾不变。
import datetime
import sys

PLAN = r"C:\AITOY\批量烧录计划.csv"
LEDG = r"C:\AITOY\批量烧录对账.csv"

# ---------- 1) 计划表 ----------
data = open(PLAN, "rb").read()
print("plan bytes before:", len(data))

old = ("# <等板子插上后填>,cookie_r25,zh,产品档cookie_r25,"
       "圣诞饼干·姜饼人款（四触点=肚子/头/帽子/脚）｜等板子插上后补 MAC\r\n").encode("utf-8")
new = ("d0:cf:13:31:63:d4,cookie_r25,zh,产品档cookie_r25,"
       "圣诞饼干·姜饼人款（四触点=肚子/头/帽子/脚）\r\n").encode("utf-8")

n = data.count(old)
print("full-line matches:", n)
if n != 1:
    print("ABORT: expected exactly 1 match")
    sys.exit(1)

data2 = data.replace(old, new)
open(PLAN, "wb").write(data2)
print("plan bytes after:", len(data2))

# ---------- 2) 对账表 ----------
d = open(LEDG, "rb").read()
print("ledger bytes before:", len(d))
print("ledger tail bytes:", d[-4:].hex())

ts = datetime.datetime.now().strftime("%Y-%m-%d %H:%M:%S")
row = (ts + ",d0:cf:13:31:63:d4,cookie_r25,zh,产品档cookie_r25,OK,OK,OK,"
       "姜饼人款·四触点=肚子/头/帽子/脚 ｜ 日志=C:\\AITOY\\_tmp\\cookie-boot.log\r\n")
if not d.endswith(b"\n"):
    d += b"\r\n"
open(LEDG, "wb").write(d + row.encode("utf-8"))
print("appended:", ts)
print("ledger bytes after:", len(d) + len(row.encode('utf-8')))
