# -*- coding: utf-8 -*-
# 修：cmd 的 for /f 把连续分隔符当一个（空 token 被吃掉）→ 可选列留空会让后面列错位。
# PS 侧对"没写"的列输出哨兵 "-"，bat 侧再把哨兵翻回"没写"。
# stdout = 打过补丁的 GBK 字节；脚本自己不写文件。
import sys

with open(r"C:\AITOY\build-test-profile.bat", "r", encoding="gbk", newline="") as f:
    txt = f.read()

def rep(old, new, label, expect=1):
    global txt
    o = old.replace("\n", "\r\n")
    n = new.replace("\n", "\r\n")
    c = txt.count(o)
    if c != expect:
        sys.exit("FAIL[%s]: found %d, expected %d" % (label, c, expect))
    txt = txt.replace(o, n)
    print("OK[%s]" % label, file=sys.stderr)

rep("""; if ($f.Count -ge 12 -and $f[11].Trim() -ne '') { $d=$f[11].Trim() } else { $d='' }; if ($f.Count -ge 13 -and $f[12].Trim() -ne '') { $s=$f[12].Trim() } else { $s='' }; $b + '|' + $t + '|' + $d + '|' + $s"`) do (
    set "P_BGM=%%b"
    set "P_FILTER=%%c"
    set "P_LED=%%d"
    set "P_SLEEP=%%e"
)""",
"""; if ($f.Count -ge 12 -and $f[11].Trim() -ne '') { $d=$f[11].Trim() } else { $d='-' }; if ($f.Count -ge 13 -and $f[12].Trim() -ne '') { $s=$f[12].Trim() } else { $s='-' }; $b + '|' + $t + '|' + $d + '|' + $s"`) do (
    set "P_BGM=%%b"
    set "P_FILTER=%%c"
    set "P_LED=%%d"
    set "P_SLEEP=%%e"
)
REM  注意：cmd 的 for /f 把**连续分隔符当一个**（空 token 会被吃掉），所以 PS 那侧
REM  对"没写"的可选列一律输出哨兵 "-"（合法取值里不会出现它）—— 四个位置才永远对齐。
REM  下面三行把哨兵翻回"这一列没写"。
if "!P_FILTER!"=="-" set "P_FILTER=off"
if "!P_LED!"=="-" set "P_LED="
if "!P_SLEEP!"=="-" set "P_SLEEP=" """.rstrip(),
    "sentinel")

sys.stdout.buffer.write(txt.encode("gbk"))
print("OK: 1 replacement", file=sys.stderr)
