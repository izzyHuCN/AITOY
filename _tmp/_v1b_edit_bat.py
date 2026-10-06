# -*- coding: utf-8 -*-
# Apply the v1b (final-tuning) edits to build-test-sens.bat (GBK + CRLF).
import sys

p = r'C:\AITOY\build-test-sens.bat'
t = open(p, 'rb').read().decode('gbk')


def J(s):
    return s.replace('\n', '\r\n')


pairs = []

# --- R1: level list in the header ---
pairs.append((
"""REM    [主推] v1  -> 0.050  基线0.06 只降**一小步** + 摇晃只**轻微**降敏
REM                           （2026-09-29 晚：真机反馈 v2/v2s 调得太猛 ——
REM                            触点太灵、摇晃太钝，所以 v1 每项只动一点）""",
"""REM    [定稿] v1b -> 0.050  触摸就用 v1 的 0.050（用户真机："恰到好处"，一个字不动）
REM                          + 摇晃"比一开始只低一点"（v1 的摇晃又太钝，所以每项
REM                            再往原始值靠一点）+ 播放音量默认 100（拉满）
REM                          编号 7，第 15 项的默认档（回车即选它）
REM    [上次] v1  -> 0.050  基线0.06 只降**一小步** + 摇晃只**轻微**降敏
REM                           （2026-09-29 晚：真机反馈 v2/v2s 调得太猛 ——
REM                            触点太灵、摇晃太钝，所以 v1 每项只动一点）"""))

# --- R2: shake section in the header ---
pairs.append((
"""REM  摇晃降敏（v1/v2/v2s 才有；真实参数与理由见 config.h 的"摇晃/推挤降敏"那一段）：
REM      [v1 微调，本次主推] push 0.15g->0.20g、保持 40->50ms、门限 60->55dps、
REM         shake 峰值 1.8g->2.0g、3 个峰 / 冷却 600ms **保持旧值不动**、
REM         板级"摇晃唤醒"冷却 1s->1.5s""",
"""REM  摇晃降敏（v1b/v1/v2/v2s 才有；真实参数与理由见 config.h 的"摇晃/推挤降敏"那一段）：
REM      [v1b 定稿，本次主推] 原始值（0.15g/40ms/60dps/1.8g/3 峰/600ms/1s）只往上动
REM         **一点点**：push 0.15g->0.18g、保持 40->45ms、门限 60->58dps、
REM         shake 峰值 1.8g->1.9g、冷却 600->700ms、板级冷却 1s->1.2s、
REM         峰数 3 **不动**（用户口径："比一开始只低一点"；v1 的 0.20g/50ms/55dps/
REM         2.0g/1.5s 又太钝了）
REM      [v1 上一版] push 0.15g->0.20g、保持 40->50ms、门限 60->55dps、
REM         shake 峰值 1.8g->2.0g、3 个峰 / 冷却 600ms **保持旧值不动**、
REM         板级"摇晃唤醒"冷却 1s->1.5s"""))

# --- R3: self-check description in the header ---
pairs.append((
"""REM      4) bin 里有 "motion desense: push_threshold_mg=N"（摇晃降敏的期望值）
REM      5) bin 里有 "volume default=<播放音量默认> pin=<0|1>"（第 1 层音量；
REM         除 loud 档外都是 70 / 0 = 生产现值，loud 是 100 / 1）""",
"""REM      4) bin 里有整行 "motion desense: push_threshold_mg=N push_min_hold_ms=N
REM         push_gyro_gate_dps=N shake_threshold_mg=N shake_min_peaks=N
REM         shake_cooldown_ms=N imu_push_cooldown_ms=N"（摇晃那 7 个旋钮**逐个**验，
REM         不只是主旋钮）
REM      5) bin 里有 "audio volume:" 那行 + "volume default=<播放音量默认> pin=<0|1>"
REM         （第 1 层音量；v1b/loud 是 100 / 1，其余档是 70 / 0 = 生产现值）"""))

# --- R4: global volume comment ---
pairs.append((
"""REM  ---- 播放音量（三层音量旋钮里的第 1 层，0~100 那个数）-----------------
REM  除 loud 档外，每个档位都是 70 / pin=0：70 = 生产现值，也是 config.h 与
REM  Kconfig（ESP_SPOT_OUTPUT_VOLUME）的缺省 —— 四个生产 sdkconfig 里没有这两个
REM  符号，走 fallback，行为与以前一个字节都不差。loud 档在它自己的块里覆盖成
REM  100 / 1。自检 5/5 拿这两个数去 bin 里 grep "volume default=<n> pin=<0|1>"，
REM  所以"loud 其实没拉满"这种事编出来就会被拦下。（第 2 层 = codec/功放模拟
REM  基准，第 3 层 = 音频文件自身的 -18 LUFS，都不在本脚本里动。）
set VOLUME=70
set VOLPIN=0""",
"""REM  ---- 播放音量（三层音量旋钮里的第 1 层，0~100 那个数）-----------------
REM  下面这两个是**兜底值**；每个档位块里都显式写了自己的 VOLUME/VOLPIN（好让
REM  tools\\check-touch-levels.ps1 能逐档对账：档位表 -> 本脚本 -> sdkconfig）。
REM  70 / pin=0 = 生产现值，也是 config.h 与 Kconfig（ESP_SPOT_OUTPUT_VOLUME）的
REM  缺省 —— 四个生产 sdkconfig 里没有这两个符号，走 fallback，行为与以前一个
REM  字节都不差。v1b / loud 是 100 / 1（第 1 层拉满 + 开机压过 NVS 里记着的旧值）。
REM  自检 5/5 拿这两个数去 bin 里 grep "audio volume:" 与
REM  "volume default=<n> pin=<0|1>"，所以"其实没拉满"这种事编出来就会被拦下。
REM  （第 2 层 = codec/功放模拟基准，第 3 层 = 音频文件自身的 -18 LUFS，
REM  都不在本脚本里动。）
set VOLUME=70
set VOLPIN=0"""))

# --- R5: insert the v1b block right before the v1 block ---
pairs.append((
"""REM  ---- v1 微调档（2026-09-29 晚，本次主推）--------------------------""",
"""REM  ---- v1b 定稿档（2026-09-29 深夜；真机定稿，第 15 项的默认档）----------
REM  用户真机口径（三句话）：
REM    1) 触摸：v1 的 0.050 "恰到好处" -> **一个字不动**（还是 0.050 / milli=50）
REM    2) 摇晃：v1 "又太钝了"，要"比一开始只低一点" -> 每个旋钮都取在
REM       原始值与 v1 之间、且**只比原始低一点点**：
REM            push_threshold_mg    原始 150 -> v1 200 -> **180**（只高 0.03g）
REM            push_min_hold_ms     原始  40 -> v1  50 -> ** 45**
REM            push_gyro_gate_dps   原始  60 -> v1  55 -> ** 58**
REM            shake_threshold_mg   原始1800 -> v1 2000 -> **1900**
REM            shake_min_peaks       原始   3 -> v1   3 -> **  3**（不动）
REM            shake_cooldown_ms    原始 600 -> v1 600 -> **700**
REM            imu_push_cooldown_ms 原始1000 -> v1 1500 -> **1200**
REM       （v2/v2s 那套是成倍地拧，本次一律不用。滤波/时序/映射与基线一致。）
REM    3) 音量：**第 1 层拉满 = 100**（Kconfig CONFIG_ESP_SPOT_OUTPUT_VOLUME=100 +
REM       _PIN=y，写进 sdkconfig.console-test-v1b）：开机默认 100，并且开机时
REM       **压过** NVS 里记着的旧值（设备可能还记着 70，不压就会被悄悄打回去）。
REM       第 2 层（codec/PA 模拟基准）与第 3 层（音频文件 -18 LUFS）都不动。
REM  sens level 标 9（0~9 里的最后一个空格）：v1b 的触摸阈值与 v1/loud 相同
REM  （都是 0.050），开机日志只能靠这个标号区分（v1 = 7，loud = 1，v1b = 9）。
REM  开机日志应有（第 16 项会把这几行抄进验收记录，只记录、不参与 PASS/FAIL）：
REM      touch sensitivity: threshold=0.050 milli=50 (sens level 9): 0.050 ...
REM      motion desense: push_threshold_mg=180 push_min_hold_ms=45 push_gyro_gate_dps=58
REM                      shake_threshold_mg=1900 shake_min_peaks=3 shake_cooldown_ms=700
REM                      imu_push_cooldown_ms=1200
REM      audio volume: 100 / 100 (codec gain -3.6dB, source ...) volume default=100 pin=1
if /i "%LEVEL%"=="v1b" (
    set MILLI=50
    set PAT=0.05
    set SENSLEVEL=9
    set PUSHMG=180
    set PUSHMS=45
    set PUSHGY=58
    set SHAKEMG=1900
    set SHAKEPK=3
    set SHAKECD=700
    set IMUCD=1200
    set VOLUME=100
    set VOLPIN=1
    set DIR=build-test-v1b
    set SDKCONF=%XZ%\\sdkconfig.console-test-v1b
    set VARIANT=档v1b 定稿 阈值0.050（= v1 的触摸，不动）+ 摇晃只比原始低一点点 + 播放音量默认100
    goto :level_ok
)

REM  ---- v1 微调档（2026-09-29 晚；上一版主推，留作对照）------------------"""))

# --- R6: per-block extra knobs + VOLUME/VOLPIN ---
blocks = [
    # tag, dir, old PUSHMG, new PUSHMG, (hold, gyro, shake mg, peaks, cd, imu cd), volume, volpin
    ("v1",    "build-test-v1",     "200", "200", ("50", "55", "2000", "3", "600", "1500"),  "70",  "0"),
    ("loud",  "build-test-loud",   "200", "200", ("50", "55", "2000", "3", "600", "1500"),  "100", "1"),
    ("custom","build-test-custom", "200", "180", ("45", "58", "1900", "3", "700", "1200"),  "100", "1"),
    ("v2",    "build-test-v2",     "300", "300", ("80", "40", "2500", "4", "1500", "3000"), "70",  "0"),
    ("v2s",   "build-test-v2s",    "300", "300", ("80", "40", "2500", "4", "1500", "3000"), "70",  "0"),
    ("base",  "build-test-v0",     "150", "150", ("40", "60", "1800", "3", "600", "1000"),  "70",  "0"),
]
for tag, d, opmg, pmg, kn, vol, vpin in blocks:
    mid = "    set CUSTOMCHK=1\n" if tag == "custom" else ""
    old = "    set PUSHMG=%s\n%s    set DIR=%s\n" % (opmg, mid, d)
    new = ("    set PUSHMG=%s\n"
           "    set PUSHMS=%s\n    set PUSHGY=%s\n    set SHAKEMG=%s\n"
           "    set SHAKEPK=%s\n    set SHAKECD=%s\n    set IMUCD=%s\n"
           "    set VOLUME=%s\n    set VOLPIN=%s\n"
           "%s    set DIR=%s\n") % (pmg, kn[0], kn[1], kn[2], kn[3], kn[4], kn[5], vol, vpin, mid, d)
    pairs.append((old, new))
for d in ("build-test-s2", "build-test-s3", "build-test-s4"):
    old = "    set PUSHMG=150\n    set DIR=%s\n" % d
    new = ("    set PUSHMG=150\n"
           "    set PUSHMS=40\n    set PUSHGY=60\n    set SHAKEMG=1800\n"
           "    set SHAKEPK=3\n    set SHAKECD=600\n    set IMUCD=1000\n"
           "    set VOLUME=70\n    set VOLPIN=0\n"
           "    set DIR=%s\n") % d
    pairs.append((old, new))

for i, (a, b) in enumerate(pairs, 1):
    a2, b2 = J(a), J(b)
    n = t.count(a2)
    if n != 1:
        print('FAIL pair %d count=%d : %r' % (i, n, a2[:70]))
        sys.exit(1)
    t = t.replace(a2, b2)

open(p, 'wb').write(t.encode('gbk'))
print('OK part-1, pairs applied: %d' % len(pairs))
