# 玩偶触摸测试 · 自动验收记录

- 时间：2026-10-07 19:03:08
- 槽位：bear_r33-zh
- 串口：COM8    设备 MAC：d0:cf:13:31:65:38
- MAC 来源：自动识别（tools\find-board-mac.ps1 从 USB 读）
- 产品档：**bear_r33**  角色 **bear_r33**  语言 **zh**  档位 tag **v1b**（来源：C:\AITOY\_tmp\touch-profile.txt）
- 期望映射（A1b/A3 的判据，来自产品档 + config.h 的 DOLL_PAD_FN_*）：`touch pads ready (profile): IO3=belly(4) IO9=hat(1) IO13=hand(2) IO14=foot(2)`
- 四个触点：IO3 = belly ｜ IO9 = hat ｜ IO13 = hand ｜ IO14 = foot（引脚功能表：C:\AITOY\esp-spot\example\xiaozhi_wakeword_up\main\boards\esp-spot\config.h）
- 固件档位：v1b  阈值 0.050  sens level 9  产物 build-test-v1b\xiaozhi.bin
- 阈值比对（A1d，按数值，容差 0.001）：期望阈值 **0.050**  ｜  实测阈值 **0.050**  ｜  档位名 **v1b**
- 开机日志里的整数：milli=50（自定义档的 threshold= 文本可能是 <unlisted>，数值看这个与上面那行）
- 摇晃参数（开机日志 motion desense 原文，7 个旋钮；不参与 PASS/FAIL）：push_threshold_mg=180  push_min_hold_ms=45  push_gyro_gate_dps=58  shake_threshold_mg=1900  shake_min_peaks=3  shake_cooldown_ms=700  imu_push_cooldown_ms=1200
- 播放音量（第 1 层 0~100；只记录、不参与 PASS/FAIL）：期望 **100 / 100**（第 15 项记录，pin=1，真源 = 该档 sdkconfig 的 CONFIG_ESP_SPOT_OUTPUT_VOLUME）｜ 实测（开机日志 audio volume 原文）**I (1410) AudioCodec: audio volume: 100 / 100 (codec gain -3.6dB, source pinned) volume default=100 pin=1**
- 档位来源：C:\AITOY\_tmp\touch-level.txt
- 固件：产品档 bear_r33（build-test-profile.bat bear_r33 flash：中文唤醒 + 智控台 + **真实映射**，开机打的是 (profile) 那一行）
- 动作窗口：19:01:37 ~ 19:03:07（90 秒）
- 汇总：PASS 6 ｜ FAIL 1 ｜ 未观察到 9（共 16 条）

## 一、结论总表

| 条目 | 判据 | 结论 |
|---|---|---|
| A0 | 云端绑定 = ag_bear_r33_zh（SQL 回读） | [PASS] |
| A1a | 资源包完整度（期望 16/16 clips + 3 bgm） | [PASS] |
| A1b | 这跑的是产品档 bear_r33 的固件（引脚映射 = touch pads ready (profile): IO3=belly(4) IO9=hat(1) IO13=hand(2) IO14=foot(2)） | [PASS] |
| A1e | 灯环/状态灯（第 12 列 led=） | [PASS] |
| A1f | 深睡（第 13 列 sleep=off） | [PASS] |
| A1c | 板子身份 = bear_r33-zh，线路 = 自建智控台 | [FAIL] |
| A1d | 期望阈值 = 0.050（档位 v1b）＝ 开机日志里的实测阈值（容差 0.001） | [PASS] |
| A2 | 唤醒「圣诞小熊」-> 本地 wake.ogg 完整播完 | [未观察到] |
| A3a | IO13（hand = 手） -> hand_1..hand_2 轮播（这里要求前 2 条） | [未观察到] |
| A3b | IO14（foot = 脚） -> foot_1..foot_2 轮播（这里要求前 2 条） | [未观察到] |
| A3c | IO3（belly = 肚子） -> belly_1..belly_4 轮播（这里要求前 2 条） | [未观察到] |
| A3d | IO9（hat = 帽子） -> hat_1.ogg | [未观察到] |
| A3f | IO7 音乐点 -> bgm pad + bgm_N | [未观察到] |
| A4 | 摇晃 -> 上行唤醒 -> 本地应答（本版口径：不播手势专属语音） | [未观察到] |
| A5 | 云端对话（>> ASR / << 回复 + 本套音色后期） | [未观察到] |
| A6 | 反向项：本地台词没漏成云端 ASR（应 0 条） | [未观察到] |

## 二、逐条证据（原始日志行）

### A0 [PASS]  云端绑定 = ag_bear_r33_zh（SQL 回读）
```
docker exec xiaozhi-esp32-server-db mysql ... -e "SELECT agent_id FROM ai_device WHERE mac_address='d0:cf:13:31:65:38'"
-> d0:cf:13:31:65:38  agent_id = ag_bear_r33_zh
```

### A1a [PASS]  资源包完整度（期望 16/16 clips + 3 bgm）
```
I (5750) DollVoice: voice pack: 16/16 clips present
I (5760) DollVoice: voice pack: 3 bgm track(s) present (music pad)
```

### A1b [PASS]  这跑的是产品档 bear_r33 的固件（引脚映射 = touch pads ready (profile): IO3=belly(4) IO9=hat(1) IO13=hand(2) IO14=foot(2)）
```
W (1350) esp_spot_s3: touch pads ready (profile): IO3=belly(4) IO9=hat(1) IO13=hand(2) IO14=foot(2) bgm=IO7 (threshold 0.05), bgm=hold1s
```

### A1e [PASS]  灯环/状态灯（第 12 列 led=）
- 说明：第 12 列缺省（= 11x1 板载单颗）：开机日志没有 ", led=IO" 后缀（那一行没变）
- （没有可引用的原始行）

### A1f [PASS]  深睡（第 13 列 sleep=off）
- 说明：显式不睡（off）：开机日志有 Deep sleep disabled 那行
```
W (1370) esp_spot_s3: Deep sleep disabled (CONFIG_ESP_SPOT_DEEP_SLEEP_TIMEOUT=0) - test build
```

### A1c [FAIL]  板子身份 = bear_r33-zh，线路 = 自建智控台
- 说明：板上这一套认出来是「」，不是 bear_r33-zh（唤醒词「sheng dan xiao xiong」显示名「圣诞小熊」）。这一对唤醒词+显示名在角色表里对应 3 套（bear-zh / bear_r08-zh / bear_r33-zh）—— 光看开机日志分不出是哪一套（不是烧错了）。板上到底是哪一套看 A0 的 SQL 回读（应 = ag_bear_r33_zh）与 A3 的四个触点
```
I (9730) CustomWakeWord: Command: sheng dan xiao xiong, Text: 圣诞小熊, Action: wake
I (5770) Application: OTA server in use: http://192.168.0.104:8002/xiaozhi/ota/
```

### A1d [PASS]  期望阈值 = 0.050（档位 v1b）＝ 开机日志里的实测阈值（容差 0.001）
```
W (1260) esp_spot_s3: touch sensitivity: threshold=0.050 milli=50 (sens level 9): 0.050 charge_times=234 sample_period_ms=11ms
W (1340) esp_spot_s3: bgm touch sensitivity: threshold=0.080 (own pad threshold, four touch pads = 0.050)
W (1120) esp_spot_s3: motion desense: push_threshold_mg=180 push_min_hold_ms=45 push_gyro_gate_dps=58 shake_threshold_mg=1900 shake_min_peaks=3 shake_cooldown_ms=700 imu_push_cooldown_ms=1200
I (1410) AudioCodec: audio volume: 100 / 100 (codec gain -3.6dB, source pinned) volume default=100 pin=1
```

### A2 [未观察到]  唤醒「圣诞小熊」-> 本地 wake.ogg 完整播完
- 说明：动作窗口里没抓到唤醒（说了吗？还是板子没在听？）
- （没有可引用的原始行）

### A3a [未观察到]  IO13（hand = 手） -> hand_1..hand_2 轮播（这里要求前 2 条）
- 说明：动作窗口里没有 IO13 的记录（摸了吗？IO13（hand = 手））
- （没有可引用的原始行）

### A3b [未观察到]  IO14（foot = 脚） -> foot_1..foot_2 轮播（这里要求前 2 条）
- 说明：动作窗口里没有 IO14 的记录（摸了吗？IO14（foot = 脚））
- （没有可引用的原始行）

### A3c [未观察到]  IO3（belly = 肚子） -> belly_1..belly_4 轮播（这里要求前 2 条）
- 说明：动作窗口里没有 IO3 的记录（摸了吗？IO3（belly = 肚子））
- （没有可引用的原始行）

### A3d [未观察到]  IO9（hat = 帽子） -> hat_1.ogg
- 说明：动作窗口里没有 IO9 的记录（摸了吗？IO9（hat = 帽子））
- （没有可引用的原始行）

### A3f [未观察到]  IO7 音乐点 -> bgm pad + bgm_N
- 说明：动作窗口里没有 IO7 的记录（摸了吗？IO7 = 音乐点）
- （没有可引用的原始行）

### A4 [未观察到]  摇晃 -> 上行唤醒 -> 本地应答（本版口径：不播手势专属语音）
- 说明：动作窗口里没有摇晃的记录（摇了吗？）
- （没有可引用的原始行）

### A5 [未观察到]  云端对话（>> ASR / << 回复 + 本套音色后期）
- 说明：云端有动静，但串口没抓到成对的 >> / <<（第 ⑧ 步说了吗？）
```
261007 18:59:04[0.9.6-00000000000000][core.providers.tts.huoshan_double_stream_apikey]-INFO-[aitoy] 同源后期已装配 voice=saturn_zh_male_tiancaitongzhuo_tob rate=-6 pitch_factor=1.0 (原生 pitch=0 半音) fx=(无)
```

### A6 [未观察到]  反向项：本地台词没漏成云端 ASR（应 0 条）
- 说明：本时间窗内云端一条 ASR 都没有（对话没发生）—— 没法证明静音生效，先让 A5 通过再看这条
- （没有可引用的原始行）

## 三、原始日志路径
- 开机日志（25s，含复位）：C:\AITOY\christmas-assets\touch-test-verify-20261007-190045.boot.log
- 动作窗口日志（90s，不复位）：C:\AITOY\christmas-assets\touch-test-verify-20261007-190045.action.log
- 云端日志（docker logs 同时间窗）：C:\AITOY\christmas-assets\touch-test-verify-20261007-190045.docker.log
- 本记录：C:\AITOY\christmas-assets\touch-test-verify-20261007-190045.md

## 四、验收动作表（照做一次就能复验）

- 本档：**v1b** 阈值 **0.05** sens level **9**（档位表 tools\touch-levels.txt；自定义档不在表里 —— A1d 拿**阈值数值**和串口日志比，不按档位号）
- 本产品档：**bear_r33**（角色 **bear_r33** / 语言 **zh**；四个触点 = IO3 belly / IO9 hat / IO13 hand / IO14 foot）—— 判据来自产品档表 tools\touch-profiles.txt

| # | 动作 | 期望日志 |
|---|---|---|
| 1 | 说唤醒词（本档 = 角色 bear_r33 的唤醒词） | `Wake word detected` + `play wake.ogg (N bytes)` + 成对 `local clip playing -> upstream muted` / `finished -> upstream resumed` |
| 2 | IO13（hand = 手） 摸两下 | 应 touch: hand 1..hand 2 + play hand_1.ogg / hand_2.ogg |
| 3 | IO14（foot = 脚） 摸两下 | 应 touch: foot 1..foot 2 + play foot_1.ogg / foot_2.ogg |
| 4 | IO3（belly = 肚子） | 应 touch: belly 1..belly 4 + play belly_1.ogg / belly_2.ogg / belly_3.ogg / belly_4.ogg |
| 5 | IO9（hat = 帽子） | 应 touch: hat_1.ogg |
| 6 | IO7 音乐点 摸一下 | `touch: bgm pad` + `bgm bgm_N.ogg requested` |
| 7 | 摇一摇（本档带摇晃降敏，要明显摇一下） | `IMU (push/shake) detected, direction=` -> 上行唤醒 `Wake word detected` -> `play wake.ogg` |
| 8 | 唤醒后说一句话（本档 = 角色 bear_r33） | 串口 `>> <ASR>` / `<< <回复>`；云端 `[aitoy] 同源后期已装配 voice=` |
