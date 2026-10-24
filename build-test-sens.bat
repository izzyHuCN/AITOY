@echo off
REM ===================================================================
REM  玩偶触摸"灵敏度档位"测试固件（= build-test 的基础上只改触摸参数）
REM
REM      build-test-sens.bat 2              只编译 -> build-test-s2\xiaozhi.bin
REM      build-test-sens.bat 2 flash        编译 + 烧录（口自动识别）
REM      build-test-sens.bat 2 flash COMx   编译 + 烧录（显式指定串口）
REM
REM  档位（阈值 = (当前值-静止值)/静止值，达到阈值就算"摸到"；越低越灵）：
REM
REM    [定稿] v1b -> 0.050  触摸就用 v1 的 0.050（用户真机："恰到好处"，一个字不动）
REM                          + 摇晃"比一开始只低一点"（v1 的摇晃又太钝，所以每项
REM                            再往原始值靠一点）+ 播放音量默认 100（拉满）
REM                          编号 7，第 15 项的默认档（回车即选它）
REM    [上次] v1  -> 0.050  基线0.06 只降**一小步** + 摇晃只**轻微**降敏
REM                           （2026-09-29 晚：真机反馈 v2/v2s 调得太猛 ——
REM                            触点太灵、摇晃太钝，所以 v1 每项只动一点）
REM    [上次] v2  -> 0.035  时序/滤波同档3 + **摇晃降敏**（偏猛，留作对照）
REM    [基线] base-> 0.060  与 build-test 同一套参数（新编到 build-test-v0\；
REM                           build-test\ 那份是留着对比的旧 bin，一个字都不动）
REM    [对比] v2s -> 0.020  同上，只把阈值再压低（更灵）
REM
REM    custom：阈值由用户在菜单第 15 项 4 号选项**当场填**（0.005~0.060 的小数）。
REM            第 15 项负责生成 sdkconfig.console-test-custom（底子 = **v1b** 那份，
REM            所以自定义档自动带上 v1b 的摇晃值 + 音量 100）并把填的
REM            数写进 _tmp\touch-level.txt；本脚本的 custom 档只读那两个文件、只编译。
REM            产物 build-test-custom\，档位标号 sens level 8。
REM    旧三档（2026-09-29 上午的单变量对照，仍可用，无摇晃降敏）：
REM      2 -> 0.035  只降阈值，滤波/时序与 build-test 完全一样（单变量对照）
REM      3 -> 0.015  + 时序/滤波加灵敏：
REM                    charge 234->468、全扫周期 11->8ms、
REM                    smooth 400->600、baseline 100->40
REM      4 -> 0.008  与档3 同一套时序参数（接近"靠近就触发"）
REM
REM  摇晃降敏（v1b/v1/v2/v2s 才有；真实参数与理由见 config.h 的"摇晃/推挤降敏"那一段）：
REM      [v1b 定稿，本次主推] 原始值（0.15g/40ms/60dps/1.8g/3 峰/600ms/1s）只往上动
REM         **一点点**：push 0.15g->0.18g、保持 40->45ms、门限 60->58dps、
REM         shake 峰值 1.8g->1.9g、冷却 600->700ms、板级冷却 1s->1.2s、
REM         峰数 3 **不动**（用户口径："比一开始只低一点"；v1 的 0.20g/50ms/55dps/
REM         2.0g/1.5s 又太钝了）
REM      [v1 上一版] push 0.15g->0.20g、保持 40->50ms、门限 60->55dps、
REM         shake 峰值 1.8g->2.0g、3 个峰 / 冷却 600ms **保持旧值不动**、
REM         板级"摇晃唤醒"冷却 1s->1.5s
REM      [v2/v2s 偏猛] push 0.30g、80ms、40dps、2.5g / 4 个峰 / 1500ms、冷却 3s
REM      目标：轻轻碰 / 拿起来 / 走人经过都不触发，明显摇一下才触发；
REM      v1 就是"只比原来钝一点点"，不是 v2 那种成倍地拧。
REM
REM  档位约定只有一份（以后改档位只改那一个文件）：
REM      C:\AITOY\tools\touch-levels.txt
REM      菜单第 15 项按它选档 / 第 16 项按它验收 / tools\check-touch-levels.ps1 保证三处一致。
REM
REM  为什么不直接复用 build-test.bat：那支写死了 build-test\ 与
REM  sdkconfig.console-test，而 build-test\ 里那份 bin 是 0.06 基线的对照物，
REM  用户已经烧过、要留着比。本脚本一行都不碰 build-test\，也不碰四份生产
REM  sdkconfig（生产四变体零影响：只读它们，不写）。
REM
REM  编完自检五条（缺一条就报错退出：不让人拿"看着像档3、其实是别的档"的
REM  bin 去烧板子 —— 第 5 个触点静默编译掉那次就是这么踩的）：
REM      1) build-test-sN\config\sdkconfig.h 里两个档位值对不对
REM      2) bin 里有 "touch sensitivity: threshold=0.0NN" 与 "sens level N"
REM      3) bin 里有 "TOUCH TEST MAPPING"（IO13=hand / IO14=foot）
REM      4) bin 里有整行 "motion desense: push_threshold_mg=N push_min_hold_ms=N
REM         push_gyro_gate_dps=N shake_threshold_mg=N shake_min_peaks=N
REM         shake_cooldown_ms=N imu_push_cooldown_ms=N"（摇晃那 7 个旋钮**逐个**验，
REM         不只是主旋钮）
REM      5) bin 里有 "audio volume:" 那行 + "volume default=<播放音量默认> pin=<0|1>"
REM         （第 1 层音量；v1b/loud 是 100 / 1，其余档是 70 / 0 = 生产现值）
REM
REM  读数/标定配套：测试菜单第 14 项（simple_touch 读数工具，5 通道实时值
REM  + 4 个候选阈值同时判定）。先读数、再决定烧哪一档，见
REM  C:\AITOY\触摸灵敏度调试.md
REM
REM  旧测试板保护闸（与 build-test.bat 同一套：只认板子 MAC，实现只走
REM  tools\find-board-mac.ps1 一处）。受保护 MAC = d0:cf:13:31:64:4c
REM  退出码：0 成功 / 1 编译或烧录失败 / 2 自检没过 / 3 没识别到串口
REM          / 4 认不出板子 MAC / 5 受保护（拒绝）/ 6 档位参数不对
REM ===================================================================
setlocal enabledelayedexpansion
set XZ=C:\AITOY\esp-spot\example\xiaozhi_wakeword_up
set LEVEL=%~1
set "CUSTOMCHK="

REM  ---- 播放音量（三层音量旋钮里的第 1 层，0~100 那个数）-----------------
REM  下面这两个是**兜底值**；每个档位块里都显式写了自己的 VOLUME/VOLPIN（好让
REM  tools\check-touch-levels.ps1 能逐档对账：档位表 -> 本脚本 -> sdkconfig）。
REM  70 / pin=0 = 生产现值，也是 config.h 与 Kconfig（ESP_SPOT_OUTPUT_VOLUME）的
REM  缺省 —— 四个生产 sdkconfig 里没有这两个符号，走 fallback，行为与以前一个
REM  字节都不差。v1b / loud 是 100 / 1（第 1 层拉满 + 开机压过 NVS 里记着的旧值）。
REM  自检 5/5 拿这两个数去 bin 里 grep "audio volume:" 与
REM  "volume default=<n> pin=<0|1>"，所以"其实没拉满"这种事编出来就会被拦下。
REM  （第 2 层 = codec/功放模拟基准，第 3 层 = 音频文件自身的 -18 LUFS，
REM  都不在本脚本里动。）
set VOLUME=70
set VOLPIN=0

REM  ---- v1b 定稿档（2026-09-29 深夜；真机定稿，第 15 项的默认档）----------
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
    set MILLI=45
    set PAT=0.045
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
    set LOUDCHK=1
    set DIR=build-test-v1b
    set SDKCONF=%XZ%\sdkconfig.console-test-v1b
    set VARIANT=档v1b 定稿 阈值0.050（= v1 的触摸，不动）+ 摇晃只比原始低一点点 + 播放音量默认100
    goto :level_ok
)

REM  ---- v1 微调档（2026-09-29 晚；上一版主推，留作对照）------------------
REM  用户口径：上次调得太猛（触点太灵、摇晃太钝），这次每项只动一小步。
REM  触摸 0.060 -> 0.050（只降 0.01，不再用 0.035/0.020）；
REM  摇晃 push 0.15g->0.20g / 保持 40->50ms / 门限 60->55dps / 板级冷却 1s->1.5s；
REM  shake 峰值 1.8g->2.0g，shake 峰数 3 与冷却 600ms 保持旧值。
REM  时序/滤波（charge 234 / 全扫 11ms）与基线一致，一个字没动。
REM v1c: historical experiment only; not the accepted release default.
if /i "%LEVEL%"=="v1c" (
    set MILLI=50
    set PAT=0.05
    set SENSLEVEL=8
    set PUSHMG=180
    set PUSHMS=45
    set PUSHGY=58
    set SHAKEMG=2000
    set SHAKEPK=3
    set SHAKECD=800
    set IMUCD=1200
    set VOLUME=100
    set VOLPIN=1
    set LOUDCHK=1
    set DIR=build-test-v1c
    set SDKCONF=%XZ%\sdkconfig.console-test-v1c
    set VARIANT=HISTORICAL EXPERIMENT v1c - NOT RELEASE DEFAULT
    goto :level_ok
)

if /i "%LEVEL%"=="v1" (
    set MILLI=50
    set PAT=0.05
    set SENSLEVEL=7
    set PUSHMG=200
    set PUSHMS=50
    set PUSHGY=55
    set SHAKEMG=2000
    set SHAKEPK=3
    set SHAKECD=600
    set IMUCD=1500
    set VOLUME=70
    set VOLPIN=0
    set DIR=build-test-v1
    set SDKCONF=%XZ%\sdkconfig.console-test-v1
    set VARIANT=档v1 阈值0.050（基线0.06 只降一小步）+ 摇晃轻微降敏（上一版主推，留作对照）
    goto :level_ok
)

REM  ---- loud 档（2026-09-29 晚：用户问"能不能把所有音量调到最大"）----------
REM  触摸/摇晃/映射与 **v1 一模一样**，一个字都不动；只把"播放音量"拉满：
REM      第 1 层（0~100 那个数）：开机默认 70 -> 100（Kconfig
REM            CONFIG_ESP_SPOT_OUTPUT_VOLUME=100，写进
REM            sdkconfig.console-test-loud），并且 pin=1
REM            （CONFIG_ESP_SPOT_OUTPUT_VOLUME_PIN=y）：开机时**压过** NVS 里
REM            记着的旧值，免得设备记着的旧 70 把"拉满"悄悄打回去。
REM      sens level 标 1：它的触摸阈值与 v1 相同（都是 0.050），开机日志只能
REM            靠这个标号区分（v1 = 7，loud = 1），所以表里也给它 1 号档位。
REM      第 2 层（codec/PA 模拟基准 = es8311 的 pa 5.0V / dac 3.3V）与
REM      第 3 层（音频文件 -18 LUFS）**都不动**。
REM  开机日志应有（第 16 项会把这一行抄进验收记录，只记录、不参与 PASS/FAIL）：
REM      audio volume: 100 / 100 (codec gain -3.6dB, source ...) volume default=100 pin=1
if /i "%LEVEL%"=="loud" (
    set MILLI=50
    set PAT=0.05
    set SENSLEVEL=1
    set PUSHMG=200
    set PUSHMS=50
    set PUSHGY=55
    set SHAKEMG=2000
    set SHAKEPK=3
    set SHAKECD=600
    set IMUCD=1500
    set VOLUME=100
    set VOLPIN=1
    set DIR=build-test-loud
    set SDKCONF=%XZ%\sdkconfig.console-test-loud
    set LOUDCHK=1
    set VARIANT=档loud 阈值0.050（= v1 的触摸/摇晃）+ 播放音量默认100 且开机压过旧值（音量拉满档）
    goto :level_ok
)

if "%LEVEL%"=="2" (
    set MILLI=35
    set PAT=0.035
    set SENSLEVEL=2
    set PUSHMG=150
    set PUSHMS=40
    set PUSHGY=60
    set SHAKEMG=1800
    set SHAKEPK=3
    set SHAKECD=600
    set IMUCD=1000
    set VOLUME=70
    set VOLPIN=0
    set DIR=build-test-s2
    set SDKCONF=%XZ%\sdkconfig.console-test-s2
    set VARIANT=档2 阈值0.035（只降阈值，滤波/时序与 build-test 相同）
    goto :level_ok
)
if "%LEVEL%"=="3" (
    set MILLI=15
    set PAT=0.015
    set SENSLEVEL=3
    set PUSHMG=150
    set PUSHMS=40
    set PUSHGY=60
    set SHAKEMG=1800
    set SHAKEPK=3
    set SHAKECD=600
    set IMUCD=1000
    set VOLUME=70
    set VOLPIN=0
    set DIR=build-test-s3
    set SDKCONF=%XZ%\sdkconfig.console-test-s3
    set VARIANT=档3 阈值0.015 + charge468/8ms/smooth600/baseline40
    goto :level_ok
)
if "%LEVEL%"=="4" (
    set MILLI=8
    set PAT=0.008
    set SENSLEVEL=4
    set PUSHMG=150
    set PUSHMS=40
    set PUSHGY=60
    set SHAKEMG=1800
    set SHAKEPK=3
    set SHAKECD=600
    set IMUCD=1000
    set VOLUME=70
    set VOLPIN=0
    set DIR=build-test-s4
    set SDKCONF=%XZ%\sdkconfig.console-test-s4
    set VARIANT=档4 阈值0.008 + 与档3 相同的时序参数
    goto :level_ok
)

REM  ---- custom 档（第 15 项 4 号选项填的数）--------------------------
REM  真值不在本脚本里：阈值/标号由第 15 项写在 C:\AITOY\_tmp\touch-level.txt，
REM  sdkconfig 由第 15 项生成（sdkconfig.console-test-custom，底子 **v1b**）。
REM  这里只做三件事：读那两个值 -> 校验文件在 -> 编。缺一样就报错退出，绝不猜。
if /i "%LEVEL%"=="custom" (
    set MILLI=
    set PAT=
    set SENSLEVEL=8
    set PUSHMG=180
    set PUSHMS=45
    set PUSHGY=58
    set SHAKEMG=1900
    set SHAKEPK=3
    set SHAKECD=700
    set IMUCD=1200
    set VOLUME=100
    set VOLPIN=1
    set CUSTOMCHK=1
    set DIR=build-test-custom
    set SDKCONF=%XZ%\sdkconfig.console-test-custom
    set VARIANT=档custom 阈值=第 15 项 4 号选项填的数 + 摇晃/音量沿用 v1b（原始值各高一点点 + 音量100）
    if not exist "C:\AITOY\_tmp\touch-level.txt" (
        echo [ERROR] 自定义档没有阈值记录：C:\AITOY\_tmp\touch-level.txt 不在
        echo         先跑菜单第 15 项 -> 选 4 填一个 0.005~0.060 的小数（它会写这个文件并生成 sdkconfig）
        exit /b 6
    )
    for /f "usebackq tokens=1,* delims==" %%a in ("C:\AITOY\_tmp\touch-level.txt") do (
        if /i "%%a"=="threshold_milli" set MILLI=%%b
        if /i "%%a"=="threshold" set PAT=%%b
    )
    if not defined MILLI (
        echo [ERROR] _tmp\touch-level.txt 里没有 threshold_milli= —— 文件被改过？
        echo         重跑菜单第 15 项 -> 4 重新填一次（它会重写这个文件）
        exit /b 6
    )
    if not exist "!SDKCONF!" (
        echo [ERROR] 自定义档的 sdkconfig 不在：!SDKCONF!
        echo         先跑菜单第 15 项 -> 4 填阈值（那一步会生成它）；本脚本只负责编译
        exit /b 6
    )
    goto :level_ok
)

if /i "%LEVEL%"=="v2" (
    set MILLI=35
    set PAT=0.035
    set SENSLEVEL=5
    set PUSHMG=300
    set PUSHMS=80
    set PUSHGY=40
    set SHAKEMG=2500
    set SHAKEPK=4
    set SHAKECD=1500
    set IMUCD=3000
    set VOLUME=70
    set VOLPIN=0
    set DIR=build-test-v2
    set SDKCONF=%XZ%\sdkconfig.console-test-v2
    set VARIANT=档v2 阈值0.035 + 时序加严 + 摇晃降敏（偏猛，留作对照）
    goto :level_ok
)
if /i "%LEVEL%"=="v2s" (
    set MILLI=20
    set PAT=0.02
    set SENSLEVEL=6
    set PUSHMG=300
    set PUSHMS=80
    set PUSHGY=40
    set SHAKEMG=2500
    set SHAKEPK=4
    set SHAKECD=1500
    set IMUCD=3000
    set VOLUME=70
    set VOLPIN=0
    set DIR=build-test-v2s
    set SDKCONF=%XZ%\sdkconfig.console-test-v2s
    set VARIANT=档v2s 阈值0.020 + 时序加严 + 摇晃降敏（更灵）
    goto :level_ok
)
if /i "%LEVEL%"=="base" (
    set MILLI=60
    set PAT=0.06
    set SENSLEVEL=0
    set PUSHMG=150
    set PUSHMS=40
    set PUSHGY=60
    set SHAKEMG=1800
    set SHAKEPK=3
    set SHAKECD=600
    set IMUCD=1000
    set VOLUME=70
    set VOLPIN=0
    set DIR=build-test-v0
    set SDKCONF=%XZ%\sdkconfig.console-test-v0
    set VARIANT=档base 基线0.06（与 build-test 同一套参数，新编一份好让开机日志带上档位行）
    goto :level_ok
)

echo.
echo [用法] build-test-sens.bat v1b^|v1^|v2^|v2s^|base^|loud^|custom^|2^|3^|4 [flash [COMx]]
echo        v1b = 定稿档：阈值0.050（= v1 的触摸，不动）+ 摇晃只比原始低一点点
echo              （180mg/45ms/58dps/1900mg/3峰/700ms/1.2s）+ 播放音量 100
echo              —— 菜单第 15 项的默认档（回车即选它）
echo        v1  = 阈值0.050 + 摇晃轻微降敏（上一版主推，留作对照）
echo        v2  = 阈值0.035 + 摇晃降敏（上次那个，偏猛，留作对照）
echo        v2s = 阈值0.020 + 摇晃降敏（更灵，供对比）
echo        base = 基线0.06（与 build-test 同参数；那份 build-test\ 的 bin 不动）
echo        loud = 阈值0.050（触摸/摇晃与 v1 同）+ 播放音量默认100、开机压过 NVS 旧值
echo               （音量拉满档；触摸阈值与 v1b 相同，只是摇晃值不同）
echo        2/3/4 = 旧三档 0.035 / 0.015 / 0.008（无摇晃降敏，单变量对照）
echo        custom = 阈值由菜单第 15 项 4 号选项填（本脚本读 _tmp\touch-level.txt）
echo        只编译不烧录：build-test-sens.bat v1b
echo        编译并烧录  ：build-test-sens.bat v1b flash COM5
exit /b 6

:level_ok
set BUILDDIR=%XZ%\%DIR%

REM ---- 旧测试板保护闸：只在 flash 这条路查（纯编译不查，省一次 USB 探测）----
if /i not "%~2"=="flash" goto :gate_done
set "PROTECTED_MAC=d0:cf:13:31:64:4c"
set "GATE_MAC="
for /f "usebackq tokens=*" %%m in (`powershell -NoProfile -ExecutionPolicy Bypass -File "C:\AITOY\tools\find-board-mac.ps1"`) do set "GATE_MAC=%%m"
if not defined GATE_MAC (
    echo.
    echo [拒绝] 认不出这块板子的 MAC —— 按用户要求不烧【绝不猜是哪一块】。
    echo        上面那行提示说了原因与下一步（USB 插好 / 不是纯充电线 / 同时只插一块板）；
    echo        也可以先跑 测试菜单第 13 项 -> 1 端口体检 看一眼。
    exit /b 4
)
if /i not "!GATE_MAC!"=="!PROTECTED_MAC!" goto :gate_ok
if /i "%AITOY_ALLOW_PROTECTED: =%"=="1" (
    echo [提示] AITOY_ALLOW_PROTECTED=1：按你的要求动受保护的那块旧测试板 !PROTECTED_MAC!
    goto :gate_done
)
echo.
echo [拒绝] 当前插着的是你的**旧测试板**（!PROTECTED_MAC!）—— 按你的要求不烧、不改。
echo        这块是你插回来继续测的那台；烧测试固件会把它的固件覆盖掉。
echo        要测别的板子：拔掉它，插上要测的那块，重跑本项。
echo        确实要动它：先 set "AITOY_ALLOW_PROTECTED=1" 再跑本脚本（显式点名才放行）。
exit /b 5
:gate_ok
echo   保护闸：当前板子 MAC = !GATE_MAC!（不是受保护那块 !PROTECTED_MAC!）—— 可以继续
:gate_done

set MSYSTEM=
set IDF_SKIP_TOOLS_CHECK=1
set IDF_SKIP_CHECK_SUBMODULES=1
set IDF_PATH=C:\AITOY\esp-idf-5.5
set PATH=C:\Espressif\tools\idf-python\3.11.2;C:\Espressif\tools\idf-git\2.44.0\cmd;%PATH%
call C:\AITOY\esp-idf-5.5\export.bat
if errorlevel 1 ( echo [ERROR] IDF 5.5 env failed & exit /b 1 )

powershell -NoProfile -Command "Get-CimInstance Win32_Process | Where-Object { $_.Name -eq 'python.exe' -and $_.CommandLine -match 'idf_monitor' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force }" >nul 2>nul
ping -n 3 127.0.0.1 >nul

cd /d %XZ%
echo === %VARIANT% ===
echo === -DSDKCONFIG=%SDKCONF% -B %BUILDDIR% ===
"C:\Espressif\python_env\idf5.5_py3.11_env\Scripts\python.exe" "%IDF_PATH%\tools\idf.py" -DSDKCONFIG="%SDKCONF%" -B "%BUILDDIR%" build
if errorlevel 1 ( echo [ERROR] build failed & exit /b 1 )

echo.
echo === 自检 1/5：配置里的档位值 ===
findstr /x /c:"#define CONFIG_ESP_SPOT_TOUCH_THRESHOLD_MILLI %MILLI%" "%BUILDDIR%\config\sdkconfig.h" >nul
if errorlevel 1 (
    echo [ERROR] 阈值没编进去：%BUILDDIR%\config\sdkconfig.h 里找不到
    echo         #define CONFIG_ESP_SPOT_TOUCH_THRESHOLD_MILLI %MILLI%
    echo         看 %SDKCONF% 里 CONFIG_ESP_SPOT_TOUCH_THRESHOLD_MILLI=%MILLI% 是否还在
    exit /b 2
)
findstr /x /c:"#define CONFIG_ESP_SPOT_TOUCH_SENS_LEVEL %SENSLEVEL%" "%BUILDDIR%\config\sdkconfig.h" >nul
if errorlevel 1 (
    echo [ERROR] 档位标号没编进去：找不到 CONFIG_ESP_SPOT_TOUCH_SENS_LEVEL %SENSLEVEL%
    exit /b 2
)
echo        OK: 阈值 milli=%MILLI%，档位 level=%SENSLEVEL%

echo === 自检 2/5：bin 里的灵敏度启动串 ===
if defined CUSTOMCHK goto :selfcheck2_custom
findstr /m /c:"touch sensitivity: threshold=%PAT%" "%BUILDDIR%\xiaozhi.bin" >nul
if errorlevel 1 (
    echo [ERROR] %BUILDDIR%\xiaozhi.bin 里没有 "touch sensitivity: threshold=%PAT%"
    echo         这份 bin 的阈值不是本档要的 %PAT%，别拿去烧
    exit /b 2
)
findstr /m /c:"sens level %SENSLEVEL%" "%BUILDDIR%\xiaozhi.bin" >nul
if errorlevel 1 (
    echo [ERROR] %BUILDDIR%\xiaozhi.bin 里没有 "sens level %SENSLEVEL%"
    exit /b 2
)
echo        OK: bin 里有 "touch sensitivity: threshold=%PAT%" 与 "sens level %SENSLEVEL%"
goto :selfcheck2_done

:selfcheck2_custom
REM  自定义档：阈值文本在 config.h 的字面量表里可能是 "<unlisted>"（0.045 这种没有字面量），
REM  所以验"这份 bin 里到底是几"要看同一个 TAG 里的整数 milli=<值>（0.045 -> milli=45）——
REM  它是编译期字面量、一定躺在 bin 里，而且只有 CONFIG_ESP_SPOT_TOUCH_THRESHOLD_MILLI
REM  真的是这个数才会出现。
findstr /m /c:"milli=%MILLI% " "%BUILDDIR%\xiaozhi.bin" >nul
if errorlevel 1 (
    echo [ERROR] %BUILDDIR%\xiaozhi.bin 里没有 "milli=%MILLI% " —— 这份 bin 的阈值不是本档要的
    echo         看 _tmp\touch-level.txt 的 threshold_milli=%MILLI% 与 %SDKCONF% 是否一致；
    echo         改过数就重跑菜单第 15 项 -> 4（重新生成 sdkconfig + 重新编译），别拿旧 bin 去烧
    exit /b 2
)
findstr /m /c:"touch sensitivity: threshold=" "%BUILDDIR%\xiaozhi.bin" >nul
if errorlevel 1 (
    echo [ERROR] %BUILDDIR%\xiaozhi.bin 里没有 "touch sensitivity: threshold=" 这串
    exit /b 2
)
echo        OK: bin 里有 "milli=%MILLI% "（自定义档按整数验；阈值文本可能是 "<unlisted>"）
:selfcheck2_done

echo === 自检 3/5：bin 里的测试映射 ===
findstr /m /c:"TOUCH TEST MAPPING" "%BUILDDIR%\xiaozhi.bin" >nul
if errorlevel 1 (
    echo [ERROR] %BUILDDIR%\xiaozhi.bin 里没有测试分支串 "TOUCH TEST MAPPING"
    echo         这份 bin 的 IO13/IO14 还是生产映射 belly/neck，别拿去验 hand/foot
    exit /b 2
)
echo        OK: bin 里有 "TOUCH TEST MAPPING" 分支

REM 自检 4/5：摇晃降敏的**全部 7 个旋钮**（v1b = 180/45/58/1900/3/700/1200；
REM v1 与 loud = 200/50/55/2000/3/600/1500；v2/v2s = 300/80/40/2500/4/1500/3000；
REM base/旧三档 = 原始值 150/40/60/1800/3/600/1000，即"没降敏"）。
REM 整行一起 grep：少一个数、或某一个数不对都会报错 —— "看着像这一档、其实是别的档"要拦住。
set DESENSE=push_threshold_mg=%PUSHMG% push_min_hold_ms=%PUSHMS% push_gyro_gate_dps=%PUSHGY% shake_threshold_mg=%SHAKEMG% shake_min_peaks=%SHAKEPK% shake_cooldown_ms=%SHAKECD% imu_push_cooldown_ms=%IMUCD%
echo === 自检 4/5：bin 里的摇晃参数（7 个旋钮整行比对）===
findstr /m /c:"motion desense: %DESENSE%" "%BUILDDIR%\xiaozhi.bin" >nul
if errorlevel 1 (
    echo [ERROR] %BUILDDIR%\xiaozhi.bin 里没有整行 "motion desense: %DESENSE%"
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
echo        OK: bin 里有整行 "motion desense: %DESENSE%"

REM 自检 5/5：播放音量（三层里的第 1 层，0~100 的**开机默认值**）—— bin 里应有两样：
REM   a) 开机日志那行 "audio volume: <现值> / 100 (codec gain ...)"（audio_codec.cc 的 Start()）
REM   b) config.h 的 DOLL_AUDIO_VOLUME_TAG（编译期字面量）"volume default=<n> pin=<0|1>"
REM v1b / loud 是 100 / 1（第 1 层拉满 + 开机压过 NVS 旧值），其余档 70 / 0
REM （= 生产现值，Kconfig 缺省 -> 走 config.h fallback）。
echo === 自检 5/5：bin 里的播放音量（audio volume 行 + 默认值字面量）===
findstr /m /c:"audio volume:" "%BUILDDIR%\xiaozhi.bin" >nul
if errorlevel 1 (
    echo [ERROR] %BUILDDIR%\xiaozhi.bin 里没有 "audio volume:" 这行（第 1 层音量的开机日志）
    echo         看 main\audio\audio_codec.cc 的 Start 函数与 config.h 的 DOLL_AUDIO_VOLUME_TAG 是否还在
    exit /b 2
)
findstr /m /c:"volume default=%VOLUME% pin=%VOLPIN%" "%BUILDDIR%\xiaozhi.bin" >nul
if errorlevel 1 (
    echo [ERROR] %BUILDDIR%\xiaozhi.bin 里没有 "volume default=%VOLUME% pin=%VOLPIN%"
    echo         本档要求的播放音量默认值没编进去（除 loud 外都应是 70 pin=0，loud 是 100 pin=1）
    echo         看 %SDKCONF% 里 CONFIG_ESP_SPOT_OUTPUT_VOLUME / CONFIG_ESP_SPOT_OUTPUT_VOLUME_PIN 是否还在
    exit /b 2
)
echo        OK: bin 里有 "audio volume:" 与 "volume default=%VOLUME% pin=%VOLPIN%"（后者就在前者的行末尾）

for %%A in ("%BUILDDIR%\xiaozhi.bin") do set BINSZ=%%~zA
set /a FREEB=4128768 - BINSZ
set /a FREEPCT=FREEB*100/4128768
echo [OK] 产物: %BUILDDIR%\xiaozhi.bin  大小 %BINSZ% 字节
echo      app 分区 0x3f0000 = 4128768 字节，余 %FREEB% 字节 （%FREEPCT%%%）

if /i "%~2"=="flash" goto :do_flash
echo.
echo 只编译（没烧）。
echo 烧录：本脚本加 flash（build-test-sens.bat %LEVEL% flash COMx），或菜单第 15 项；
echo       批量烧录台也行 —— 计划表的「固件类型」写成 测试灵敏度%LEVEL%（见 批量烧录计划.csv）。
echo       自定义档（custom）**不走批量烧录台**：计划表里没法写那个阈值。
exit /b 0

:do_flash
set "PORT=%~3"
if not defined PORT (
    for /f "usebackq tokens=*" %%p in (`powershell -NoProfile -ExecutionPolicy Bypass -File "C:\AITOY\tools\find-com-port.ps1"`) do set "PORT=%%p"
)
if not defined PORT (
    echo.
    echo [ERROR] 没识别到串口，不烧了【不猜端口】—— 请按上面的提示先让板子出现在系统里
    echo         也可以显式指定：build-test-sens.bat %LEVEL% flash COMx
    exit /b 3
)
echo === flashing %DIR% to !PORT! ===
powershell -NoProfile -ExecutionPolicy Bypass -File "C:\AITOY\tools\flash-app-safe.ps1" -Port !PORT! -App "%BUILDDIR%\xiaozhi.bin"
if errorlevel 1 ( echo [ERROR] flash failed & exit /b 1 )
echo [OK] 已烧录：%VARIANT%   串口 !PORT!
if defined CUSTOMCHK (
    echo      开机日志应有：touch sensitivity: threshold=^(本值的字面量，或 <unlisted>^) milli=%MILLI% ^(sens level %SENSLEVEL%^)
    echo                     ^(自定义档的数值证据是 milli=%MILLI%^；同一行后面还有 %.3f 的真实值^)
) else (
    echo      开机日志应有：touch sensitivity: threshold=%PAT% milli=%MILLI% ^(sens level %SENSLEVEL%^)
)
echo                     与 motion desense: push_threshold_mg=%PUSHMG% ...
if defined LOUDCHK (
    echo      本档的播放音量是**拉满的**（第 1 层 0~100）：开机日志应有
    echo          audio volume: 100 / 100 ^(codec gain -3.6dB, source ...^) volume default=100 pin=1
    echo                    第 16 项会把 audio volume 那行抄进验收记录（只记录、不参与 PASS/FAIL）。
    echo                    它管的是"第 1 层"（0~100 那个数）；第 2 层 codec/PA 基准、
    echo                    第 3 层音频文件响度（-18 LUFS）都没动。
)
echo                     第 16 项验收按**阈值数值**比对（自定义档也认），并把 motion desense
echo                     那行（7 个摇晃旋钮）与 audio volume 那行记进验收记录。
echo      接着烧资源包 + 绑云端：菜单第 15 项，或 flash-assets.bat santa zh !PORT!
exit /b 0
