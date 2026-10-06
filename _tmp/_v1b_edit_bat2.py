# -*- coding: utf-8 -*-
# Part 2 of the v1b edits for build-test-sens.bat (GBK + CRLF).
import sys

p = r'C:\AITOY\build-test-sens.bat'
t = open(p, 'rb').read().decode('gbk')


def J(s):
    return s.replace('\n', '\r\n')


pairs = []

# --- custom level: base sdkconfig / wording ---
pairs.append((
"""REM    custom：阈值由用户在菜单第 15 项 4 号选项**当场填**（0.005~0.060 的小数）。
REM            第 15 项负责生成 sdkconfig.console-test-custom（底子 = v1 那份）并把填的
REM            数写进 _tmp\\touch-level.txt；本脚本的 custom 档只读那两个文件、只编译。
REM            产物 build-test-custom\\，档位标号 sens level 8。""",
"""REM    custom：阈值由用户在菜单第 15 项 4 号选项**当场填**（0.005~0.060 的小数）。
REM            第 15 项负责生成 sdkconfig.console-test-custom（底子 = **v1b** 那份，
REM            所以自定义档自动带上 v1b 的摇晃值 + 音量 100）并把填的
REM            数写进 _tmp\\touch-level.txt；本脚本的 custom 档只读那两个文件、只编译。
REM            产物 build-test-custom\\，档位标号 sens level 8。"""))

pairs.append((
"""REM  sdkconfig 由第 15 项生成（sdkconfig.console-test-custom，底子 v1）。""",
"""REM  sdkconfig 由第 15 项生成（sdkconfig.console-test-custom，底子 **v1b**）。"""))

pairs.append((
"""    set VARIANT=档custom 阈值=第 15 项 4 号选项填的数 + 摇晃沿用 v1 的轻微降敏""",
"""    set VARIANT=档custom 阈值=第 15 项 4 号选项填的数 + 摇晃/音量沿用 v1b（原始值各高一点点 + 音量100）"""))

# --- v1b block: LOUDCHK so the flash-time hint fires for it too ---
pairs.append((
"""    set SHAKECD=700
    set IMUCD=1200
    set VOLUME=100
    set VOLPIN=1
    set DIR=build-test-v1b""",
"""    set SHAKECD=700
    set IMUCD=1200
    set VOLUME=100
    set VOLPIN=1
    set LOUDCHK=1
    set DIR=build-test-v1b"""))

# --- self-check 4: the whole 7-knob desense line ---
pairs.append((
"""REM 自检 4/5：摇晃降敏（v1 = 200 轻微，v2/v2s = 300，base/旧三档 = 150 即"没降敏"）——
REM 两个方向都验：该带降敏的没带会报错，不该带的也不会被误认成带了。
echo === 自检 4/5：bin 里的摇晃降敏参数 ===
findstr /m /c:"motion desense: push_threshold_mg=%PUSHMG%" "%BUILDDIR%\\xiaozhi.bin" >nul
if errorlevel 1 (
    echo [ERROR] %BUILDDIR%\\xiaozhi.bin 里没有 "motion desense: push_threshold_mg=%PUSHMG%"
    echo         本档要求的摇晃阈值没编进去：v1 要 200，v2/v2s 要 300，base/旧三档要 150
    echo         看 %SDKCONF% 里 CONFIG_ESP_SPOT_PUSH_THRESHOLD_MG 是否还在
    exit /b 2
)
echo        OK: bin 里有 "motion desense: push_threshold_mg=%PUSHMG%\"""",
"""REM 自检 4/5：摇晃降敏的**全部 7 个旋钮**（v1b = 180/45/58/1900/3/700/1200；
REM v1 与 loud = 200/50/55/2000/3/600/1500；v2/v2s = 300/80/40/2500/4/1500/3000；
REM base/旧三档 = 原始值 150/40/60/1800/3/600/1000，即"没降敏"）。
REM 整行一起 grep：少一个数、或某一个数不对都会报错 —— "看着像这一档、其实是别的档"要拦住。
set DESENSE=push_threshold_mg=%PUSHMG% push_min_hold_ms=%PUSHMS% push_gyro_gate_dps=%PUSHGY% shake_threshold_mg=%SHAKEMG% shake_min_peaks=%SHAKEPK% shake_cooldown_ms=%SHAKECD% imu_push_cooldown_ms=%IMUCD%
echo === 自检 4/5：bin 里的摇晃参数（7 个旋钮整行比对）===
findstr /m /c:"motion desense: %DESENSE%" "%BUILDDIR%\\xiaozhi.bin" >nul
if errorlevel 1 (
    echo [ERROR] %BUILDDIR%\\xiaozhi.bin 里没有整行 "motion desense: %DESENSE%"
    echo         本档要求的 7 个摇晃参数没编进去（或其中一个数不对）。各档应是：
    echo           v1b        180 / 45 / 58 / 1900 / 3 / 700  / 1200
    echo           v1 / loud  200 / 50 / 55 / 2000 / 3 / 600  / 1500
    echo           v2 / v2s   300 / 80 / 40 / 2500 / 4 / 1500 / 3000
    echo           base/2/3/4 150 / 40 / 60 / 1800 / 3 / 600  / 1000
    echo         看 %SDKCONF% 里那 7 个 CONFIG_ESP_SPOT_*（IMU_PUSH_COOLDOWN_MS /
    echo         PUSH_THRESHOLD_MG / PUSH_MIN_HOLD_MS / PUSH_GYRO_GATE_DPS /
    echo         SHAKE_THRESHOLD_MG / SHAKE_MIN_PEAKS / SHAKE_COOLDOWN_MS）在不在、对不对
    exit /b 2
)
echo        OK: bin 里有整行 "motion desense: %DESENSE%\""""))

# --- self-check 5: audio volume line + default tag ---
pairs.append((
"""REM 自检 5/5：播放音量（三层里的第 1 层，0~100 的**开机默认值**）—— bin 里应带
REM config.h 的 DOLL_AUDIO_VOLUME_TAG（编译期字面量）："volume default=<n> pin=<0|1>"。
REM 除 loud 档外都是 70 / 0（= 生产现值，Kconfig 缺省 -> 走 config.h fallback），
REM loud 档是 100 / 1。这一条对每个档都在验"这份 bin 的播放音量默认值到底对不对"。
echo === 自检 5/5：bin 里的播放音量默认值 ===
findstr /m /c:"volume default=%VOLUME% pin=%VOLPIN%" "%BUILDDIR%\\xiaozhi.bin" >nul
if errorlevel 1 (
    echo [ERROR] %BUILDDIR%\\xiaozhi.bin 里没有 "volume default=%VOLUME% pin=%VOLPIN%"
    echo         本档要求的播放音量默认值没编进去（除 loud 外都应是 70 pin=0，loud 是 100 pin=1）
    echo         看 %SDKCONF% 里 CONFIG_ESP_SPOT_OUTPUT_VOLUME / CONFIG_ESP_SPOT_OUTPUT_VOLUME_PIN 是否还在
    exit /b 2
)
echo        OK: bin 里有 "volume default=%VOLUME% pin=%VOLPIN%"（就在开机日志 "audio volume:" 那行末尾）""",
"""REM 自检 5/5：播放音量（三层里的第 1 层，0~100 的**开机默认值**）—— bin 里应有两样：
REM   a) 开机日志那行 "audio volume: <现值> / 100 (codec gain ...)"（audio_codec.cc 的 Start()）
REM   b) config.h 的 DOLL_AUDIO_VOLUME_TAG（编译期字面量）"volume default=<n> pin=<0|1>"
REM v1b / loud 是 100 / 1（第 1 层拉满 + 开机压过 NVS 旧值），其余档 70 / 0
REM （= 生产现值，Kconfig 缺省 -> 走 config.h fallback）。
echo === 自检 5/5：bin 里的播放音量（audio volume 行 + 默认值字面量）===
findstr /m /c:"audio volume:" "%BUILDDIR%\\xiaozhi.bin" >nul
if errorlevel 1 (
    echo [ERROR] %BUILDDIR%\\xiaozhi.bin 里没有 "audio volume:" 这行（第 1 层音量的开机日志）
    echo         看 main\\audio\\audio_codec.cc 的 Start() 与 config.h 的 DOLL_AUDIO_VOLUME_TAG 是否还在
    exit /b 2
)
findstr /m /c:"volume default=%VOLUME% pin=%VOLPIN%" "%BUILDDIR%\\xiaozhi.bin" >nul
if errorlevel 1 (
    echo [ERROR] %BUILDDIR%\\xiaozhi.bin 里没有 "volume default=%VOLUME% pin=%VOLPIN%"
    echo         本档要求的播放音量默认值没编进去（除 loud 外都应是 70 pin=0，loud 是 100 pin=1）
    echo         看 %SDKCONF% 里 CONFIG_ESP_SPOT_OUTPUT_VOLUME / CONFIG_ESP_SPOT_OUTPUT_VOLUME_PIN 是否还在
    exit /b 2
)
echo        OK: bin 里有 "audio volume:" 与 "volume default=%VOLUME% pin=%VOLPIN%"（后者就在前者的行末尾）"""))

# --- usage text ---
pairs.append((
"""echo [用法] build-test-sens.bat v1^|v2^|v2s^|base^|custom^|2^|3^|4 [flash [COMx]]
echo        v1  = 阈值0.050 + 摇晃轻微降敏（主推，菜单第 15 项的默认档）
echo        v2  = 阈值0.035 + 摇晃降敏（上次那个，偏猛，留作对照）
echo        v2s = 阈值0.020 + 摇晃降敏（更灵，供对比）
echo        base = 基线0.06（与 build-test 同参数；那份 build-test\\ 的 bin 不动）
echo        loud = 阈值0.050（触摸/摇晃与 v1 同）+ 播放音量默认100、开机压过 NVS 旧值（音量拉满档）
echo        2/3/4 = 旧三档 0.035 / 0.015 / 0.008（无摇晃降敏，单变量对照）
echo        custom = 阈值由菜单第 15 项 4 号选项填（本脚本读 _tmp\\touch-level.txt）
echo        只编译不烧录：build-test-sens.bat v1
echo        编译并烧录  ：build-test-sens.bat v1 flash COM5""",
"""echo [用法] build-test-sens.bat v1b^|v1^|v2^|v2s^|base^|loud^|custom^|2^|3^|4 [flash [COMx]]
echo        v1b = 定稿档：阈值0.050（= v1 的触摸，不动）+ 摇晃只比原始低一点点
echo              （180mg/45ms/58dps/1900mg/3峰/700ms/1.2s）+ 播放音量 100
echo              —— 菜单第 15 项的默认档（回车即选它）
echo        v1  = 阈值0.050 + 摇晃轻微降敏（上一版主推，留作对照）
echo        v2  = 阈值0.035 + 摇晃降敏（上次那个，偏猛，留作对照）
echo        v2s = 阈值0.020 + 摇晃降敏（更灵，供对比）
echo        base = 基线0.06（与 build-test 同参数；那份 build-test\\ 的 bin 不动）
echo        loud = 阈值0.050（触摸/摇晃与 v1 同）+ 播放音量默认100、开机压过 NVS 旧值
echo               （音量拉满档；触摸阈值与 v1b 相同，只是摇晃值不同）
echo        2/3/4 = 旧三档 0.035 / 0.015 / 0.008（无摇晃降敏，单变量对照）
echo        custom = 阈值由菜单第 15 项 4 号选项填（本脚本读 _tmp\\touch-level.txt）
echo        只编译不烧录：build-test-sens.bat v1b
echo        编译并烧录  ：build-test-sens.bat v1b flash COM5"""))

# --- flash-time echo ---
pairs.append((
"""if defined LOUDCHK (
    echo      本档是**音量拉满档**：开机日志应有 audio volume: 100 / 100 ^(codec gain -3.6dB, source ...^) volume default=100 pin=1
    echo                    第 16 项会把 audio volume 那行抄进验收记录（只记录、不参与 PASS/FAIL）。
    echo                    它管的是"第 1 层"（0~100 那个数）；第 2 层 codec/PA 基准、第 3 层音频文件响度都没动。
)
echo                     第 16 项验收按**阈值数值**比对（自定义档也认），并把 motion desense 那行记进验收记录。""",
"""if defined LOUDCHK (
    echo      本档的播放音量是**拉满的**（第 1 层 0~100）：开机日志应有
    echo          audio volume: 100 / 100 ^(codec gain -3.6dB, source ...^) volume default=100 pin=1
    echo                    第 16 项会把 audio volume 那行抄进验收记录（只记录、不参与 PASS/FAIL）。
    echo                    它管的是"第 1 层"（0~100 那个数）；第 2 层 codec/PA 基准、
    echo                    第 3 层音频文件响度（-18 LUFS）都没动。
)
echo                     第 16 项验收按**阈值数值**比对（自定义档也认），并把 motion desense
echo                     那行（7 个摇晃旋钮）与 audio volume 那行记进验收记录。"""))

for i, (a, b) in enumerate(pairs, 1):
    a2, b2 = J(a), J(b)
    n = t.count(a2)
    if n != 1:
        print('FAIL pair %d count=%d : %r' % (i, n, a2[:70]))
        sys.exit(1)
    t = t.replace(a2, b2)

open(p, 'wb').write(t.encode('gbk'))
print('OK part-2, pairs applied: %d' % len(pairs))
