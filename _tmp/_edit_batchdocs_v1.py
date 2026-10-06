# -*- coding: utf-8 -*-
"""批量烧录计划.csv 的说明块 + 批量烧录_怎么用.md 的固件类型表：补上 v1（以及代码里已有但说明漏掉的 base/v2/v2s）。"""
import io

# ---------- 1) CSV（UTF-8 + BOM，CRLF）----------
P = r"C:\AITOY\批量烧录计划.csv"
b = io.open(P, "rb").read()
has_bom = b[:3] == b"\xef\xbb\xbf"
t = b.decode("utf-8-sig")
CR = "\r\n"
assert b.count(b"\r\n") == b.count(b"\n")
o = t
def rep(a, bb, name="csv"):
    global t
    a, bb = a.replace("\n", CR), bb.replace("\n", CR)
    assert t.count(a) == 1, "%s anchor x%d: %r" % (name, t.count(a), a[:60])
    t = t.replace(a, bb)

rep("""#    固件类型    生产中文 / 生产英文 / 测试触摸 / 测试灵敏度2 / 测试灵敏度3 / 测试灵敏度4
#                生产中文 = build-console.bat cn flash（中文唤醒 + 智控台线路）
#                生产英文 = build-console.bat en flash（英文唤醒 + 智控台线路）
#                测试触摸 = build-test.bat flash（中文唤醒 + 智控台 + IO13=hand_1/2、IO14=foot_1/2；
#                           只对 zh 有意义 —— 这份固件是中文唤醒的，配 en/es 包永远唤不醒）
#                测试灵敏度2/3/4 = build-test-sens.bat 2|3|4 flash（同一份测试映射固件，只把触摸
#                           阈值调低：0.035 / 0.015 / 0.008；档3、档4 另把触摸时序参数调灵。
#                           各自编在 build-test-s2 / s3 / s4，互不覆盖；也**不动** build-test。
#                           这三档同样是中文唤醒，只对 zh 有意义。
#                           先跑测试菜单第 14 项读数，再决定烧哪一档 —— 见 触摸灵敏度调试.md
""",
"""#    固件类型    生产中文 / 生产英文 / 测试触摸 / 测试灵敏度v1 / 测试灵敏度base / 测试灵敏度v2 /
#                测试灵敏度v2s / 测试灵敏度2 / 测试灵敏度3 / 测试灵敏度4
#                生产中文 = build-console.bat cn flash（中文唤醒 + 智控台线路）
#                生产英文 = build-console.bat en flash（英文唤醒 + 智控台线路）
#                测试触摸 = build-test.bat flash（中文唤醒 + 智控台 + IO13=hand_1/2、IO14=foot_1/2；
#                           只对 zh 有意义 —— 这份固件是中文唤醒的，配 en/es 包永远唤不醒）
#                测试灵敏度v1 = build-test-sens.bat v1 flash（0.050 + 摇晃轻微降敏，**本次主推**；
#                           编在 build-test-v1，2026-09-29 晚"每项只动一小步"那一档）
#                测试灵敏度base/v2/v2s = build-test-sens.bat base|v2|v2s flash（0.060 基线 /
#                           0.035 / 0.020；v2、v2s 另带成倍摇晃降敏，真机反馈"调得太猛"）
#                测试灵敏度2/3/4 = build-test-sens.bat 2|3|4 flash（同一份测试映射固件，只把触摸
#                           阈值调低：0.035 / 0.015 / 0.008；档3、档4 另把触摸时序参数调灵。
#                           各自编在 build-test-s2 / s3 / s4，互不覆盖；也**不动** build-test。
#                           以上测试档都是中文唤醒，只对 zh 有意义。
#                           先跑测试菜单第 14 项读数，再决定烧哪一档 —— 见 触摸灵敏度调试.md
#                           想烧别的阈值：测试菜单第 15 项 -> 4 自定义（要当场填数、要生成
#                           sdkconfig），本表不提供那一档 —— 计划表里没法写那个数。
""")
assert t != o
io.open(P, "w", encoding="utf-8-sig" if has_bom else "utf-8", newline="").write(t)
print("[ok] 计划表说明补了 v1/base/v2/v2s；bom", has_bom)

# ---------- 2) 批量烧录_怎么用.md ----------
P2 = r"C:\AITOY\批量烧录_怎么用.md"
t2 = io.open(P2, "r", encoding="utf-8", newline="").read()
o2 = t2
CRLF = "\r\n" if "\r\n" in t2 else "\n"
def rep2(a, b):
    global t2
    a, b = a.replace("\n", CRLF), b.replace("\n", CRLF)
    assert t2.count(a) == 1, "md anchor x%d: %r" % (t2.count(a), a[:60])
    t2 = t2.replace(a, b)

rep2("""`固件类型` 三个取值（写进计划表的那一列）：

| 固件类型 | 实际敲的命令 | 唤醒语言 | 说明 |
| --- | --- | --- | --- |
| `生产中文` | `build-console.bat cn flash <口>` | 中文 | 中文唤醒 + 智控台线路 |
| `生产英文` | `build-console.bat en flash <口>` | 英文 | 英文唤醒 + 智控台线路（en/es 包都装这个） |
| `测试触摸` | `build-test.bat flash <口>` | 中文 | 中文唤醒 + 智控台 + `IO13=hand_1/2`、`IO14=foot_1/2`（只对 `zh` 有意义） |
""",
"""`固件类型` 的取值（写进计划表的那一列；生产两种 + 触摸测试那一组）：

| 固件类型 | 实际敲的命令 | 唤醒语言 | 说明 |
| --- | --- | --- | --- |
| `生产中文` | `build-console.bat cn flash <口>` | 中文 | 中文唤醒 + 智控台线路 |
| `生产英文` | `build-console.bat en flash <口>` | 英文 | 英文唤醒 + 智控台线路（en/es 包都装这个） |
| `测试触摸` | `build-test.bat flash <口>` | 中文 | 中文唤醒 + 智控台 + `IO13=hand_1/2`、`IO14=foot_1/2`（只对 `zh` 有意义） |
| `测试灵敏度v1` | `build-test-sens.bat v1 flash <口>` | 中文 | 触摸阈值 0.050 + 摇晃轻微降敏（**本次主推**，2026-09-29 晚） |
| `测试灵敏度base` | `build-test-sens.bat base flash <口>` | 中文 | 阈值 0.060（生产基线，同参数新编一份） |
| `测试灵敏度v2` | `build-test-sens.bat v2 flash <口>` | 中文 | 阈值 0.035 + 成倍摇晃降敏（上次那个，偏猛） |
| `测试灵敏度v2s` | `build-test-sens.bat v2s flash <口>` | 中文 | 阈值 0.020 + 成倍摇晃降敏（更灵） |
| `测试灵敏度2/3/4` | `build-test-sens.bat 2\\|3\\|4 flash <口>` | 中文 | 旧单变量对照：0.035 / 0.015 / 0.008（无摇晃降敏） |

> 想烧别的触摸阈值：用测试菜单**第 15 项 -> 4 自定义**（当场填 0.005~0.060 的小数，
> 它会生成 `sdkconfig.console-test-custom` 并编到 `build-test-custom\\`）——
> 批量烧录台不提供这一档，因为计划表里没法写那个数。
""")
assert t2 != o2
io.open(P2, "w", encoding="utf-8", newline="").write(t2)
print("[ok] 批量烧录_怎么用.md 的固件类型表已补")
