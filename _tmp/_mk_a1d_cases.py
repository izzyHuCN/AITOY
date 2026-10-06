# -*- coding: utf-8 -*-
"""离线验 A1d 的输入件（全部落在 C:\\AITOY\\_tmp\\）。
   合成的"开机日志"只有一行灵敏度串 —— 格式照 bin 里躺着的那条采样串
   （_tmp\\_bin_greps.txt 里能看到原文），其余行故意没有，好让别的判据显示"未观察到"。"""
import io

TMP = r"C:\AITOY\_tmp"
CR = "\r\n"

def w(name, lines):
    io.open(TMP + "\\" + name, "w", encoding="utf-8", newline="").write(CR.join(lines) + CR)
    print("wrote", name)

# ---- 档位记录：自定义档（第 15 项 4 号选项填 0.05）----
w("_a1d_lv_custom.txt", [
    "# written by ESP-Spot test menu item 15 - the touch level in use. ASCII only.",
    "# tag=custom = the threshold was typed by the user (choice 4), not from the table.",
    "sel=4",
    "tag=custom",
    "threshold=0.050",
    "threshold_text=0.050",
    "threshold_milli=50",
    "sens_level=8",
    "builddir=build-test-custom",
    "sdkconfig=sdkconfig.console-test-custom",
    "title=custom threshold typed in item 15 (v1 sdkconfig, touch threshold replaced)",
    "burner=build-test-sens.bat custom",
    "when=2026-09-29 21:30:00",
])

# ---- 档位记录：v1（档位表 1 号，threshold_text=0.05，bin 里是 0.050）----
w("_a1d_lv_v1.txt", [
    "# written by ESP-Spot test menu item 15 - the touch level in use. ASCII only.",
    "sel=1",
    "tag=v1",
    "threshold=0.050",
    "threshold_text=0.05",
    "sens_level=7",
    "builddir=build-test-v1",
    "sdkconfig=sdkconfig.console-test-v1",
    "title=FINE-TUNE (current run): 0.050 ... default of item 15",
    "burner=build-test-sens.bat v1",
    "when=2026-09-29 21:30:00",
])

PREFIX = "W (1234) esp_spot_board: "
TAIL = " charge_times=234 sample_period_ms=11ms"

# 情形 1：期望 0.050 / 实测 0.050（自定义档：文本 <unlisted>，数值看 milli 与同一行 %.3f）
w("_a1d_case1.boot.log", [
    "I (1200) boot: ESP-IDF v5.5.5",
    PREFIX + "touch sensitivity: threshold=<unlisted> milli=50 (sens level 8): 0.050" + TAIL,
    PREFIX + "motion desense: push_threshold_mg=200 push_min_hold_ms=50 push_gyro_gate_dps=55 shake_threshold_mg=2000 shake_min_peaks=3 shake_cooldown_ms=600 imu_push_cooldown_ms=1500",
])

# 情形 2：期望 0.050 / 实测 0.060（板上那份和记录的不是同一个阈值）
w("_a1d_case2.boot.log", [
    "I (1200) boot: ESP-IDF v5.5.5",
    PREFIX + "touch sensitivity: threshold=<unlisted> milli=60 (sens level 8): 0.060" + TAIL,
    PREFIX + "motion desense: push_threshold_mg=200 push_min_hold_ms=50 push_gyro_gate_dps=55 shake_threshold_mg=2000 shake_min_peaks=3 shake_cooldown_ms=600 imu_push_cooldown_ms=1500",
])

# 情形 3：日志里没有那一行（老固件）
w("_a1d_case3.boot.log", [
    "I (1200) boot: ESP-IDF v5.5.5",
    "I (1300) esp_spot_board: touch pads ready: nose=IO3 hat=IO9 belly=IO13 neck=IO14 bgm=IO7 (threshold 0.06)",
])

# 情形 4（附赠）：v1 档，期望 0.050 实测 0.050（文本是 0.050，milli=50，sens level 7）
w("_a1d_case4_v1.boot.log", [
    "I (1200) boot: ESP-IDF v5.5.5",
    PREFIX + "touch sensitivity: threshold=0.050 milli=50 (sens level 7): 0.050" + TAIL,
    PREFIX + "motion desense: push_threshold_mg=200 push_min_hold_ms=50 push_gyro_gate_dps=55 shake_threshold_mg=2000 shake_min_peaks=3 shake_cooldown_ms=600 imu_push_cooldown_ms=1500",
])

# 空的动作日志（离线跑用；脚本读不到就是空字符串）
io.open(TMP + "\\_a1d_empty.action.log", "w", encoding="utf-8", newline="").write("")
print("wrote _a1d_empty.action.log")
