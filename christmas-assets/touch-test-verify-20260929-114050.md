# 玩偶触摸测试 · 自动验收记录

- 时间：2026-09-29 11:42:55
- 槽位：santa-zh
- 串口：COM7    设备 MAC：d0:cf:13:31:64:48
- MAC 来源：自动识别（tools\find-board-mac.ps1 从 USB 读）
- 固件：build-test（sdkconfig.console-test，CONFIG_ESP_SPOT_TOUCH_TEST_MAPPING=y）
- 动作窗口：11:41:27 ~ 11:42:54（90 秒）
- 汇总：PASS 8 ｜ FAIL 3 ｜ 未观察到 3（共 14 条）

## 一、结论总表

| 条目 | 判据 | 结论 |
|---|---|---|
| A0 | 云端绑定 = ag_santa_zh（SQL 回读） | [PASS] |
| A1a | 资源包完整度（期望 16/16 clips + 3 bgm） | [PASS] |
| A1b | 这跑的是测试映射固件（IO13=hand / IO14=foot） | [PASS] |
| A1c | 板子身份 = santa-zh，线路 = 自建智控台 | [FAIL] |
| A2 | 唤醒「圣诞老人」-> 本地 wake.ogg 完整播完 | [未观察到] |
| A3a | IO13 肚子点 -> hand_1 / hand_2 轮播 | [FAIL] |
| A3b | IO14 脖子点 -> foot_1 / foot_2 轮播 | [PASS] |
| A3c | IO3 鼻子点短按 -> nose_1 | [PASS] |
| A3d | IO3 鼻子点长按 -> nose_long | [未观察到] |
| A3e | IO9 帽子点 -> hat_1 | [PASS] |
| A3f | IO7 音乐点 -> bgm pad + bgm_N | [PASS] |
| A4 | 摇晃 -> 上行唤醒 -> 本地应答（本版口径：不播手势专属语音） | [PASS] |
| A5 | 云端对话（>> ASR / << 回复 + 本套音色后期） | [FAIL] |
| A6 | 反向项：本地台词没漏成云端 ASR（应 0 条） | [未观察到] |

## 二、逐条证据（原始日志行）

### A0 [PASS]  云端绑定 = ag_santa_zh（SQL 回读）
```
docker exec xiaozhi-esp32-server-db mysql ... -e "SELECT agent_id FROM ai_device WHERE mac_address='d0:cf:13:31:64:48'"
-> d0:cf:13:31:64:48  agent_id = ag_santa_zh
```

### A1a [PASS]  资源包完整度（期望 16/16 clips + 3 bgm）
```
I (5700) DollVoice: voice pack: 16/16 clips present
I (5710) DollVoice: voice pack: 3 bgm track(s) present (music pad)
```

### A1b [PASS]  这跑的是测试映射固件（IO13=hand / IO14=foot）
```
W (1300) esp_spot_s3: TOUCH TEST MAPPING (belly pad IO13 -> hand_1/hand_2, neck pad IO14 -> foot_1/foot_2)
W (1310) esp_spot_s3: touch pads ready (test mapping): nose=IO3 hand=IO13 foot=IO14 hat=IO9 bgm=IO7 (threshold 0.06)
```

### A1c [FAIL]  板子身份 = santa-zh，线路 = 自建智控台
- 说明：板上这一套认出来是「」，不是 santa-zh（唤醒词「sheng dan lao ren」显示名「圣诞老人」）
```
I (8730) CustomWakeWord: Command: sheng dan lao ren, Text: 圣诞老人, Action: wake
I (5720) Application: OTA server in use: http://192.168.0.104:8002/xiaozhi/ota/
```

### A2 [未观察到]  唤醒「圣诞老人」-> 本地 wake.ogg 完整播完
- 说明：有 play wake.ogg，但没有「Wake word detected」行（更像是摇晃触发的上行唤醒）
```
I (39200) Application: Wake word detected: ҉up
I (69040) Application: Wake word detected: ҉up
I (39840) DollVoice: play wake.ogg (6736 bytes)
I (70140) DollVoice: play wake.ogg (6736 bytes)
I (36710) DollVoice: local clip finished -> upstream resumed
I (38880) DollVoice: local clip playing -> upstream muted
I (39100) DollVoice: local clip finished -> upstream resumed
I (39110) DollVoice: local clip playing -> upstream muted
I (39160) DollVoice: local clip finished -> upstream resumed
I (39170) DollVoice: local clip playing -> upstream muted
I (39280) DollVoice: local clip finished -> upstream resumed
I (39280) DollVoice: local clip playing -> upstream muted
I (42120) DollVoice: local clip finished -> upstream resumed
I (42120) DollVoice: local clip playing -> upstream muted
I (46680) DollVoice: local clip finished -> upstream resumed
I (46680) DollVoice: local clip playing -> upstream muted
I (47200) DollVoice: local clip finished -> upstream resumed
I (47200) DollVoice: local clip playing -> upstream muted
I (53340) DollVoice: local clip finished -> upstream resumed
I (53340) DollVoice: local clip playing -> upstream muted
I (58340) DollVoice: local clip finished -> upstream resumed
I (58340) DollVoice: local clip playing -> upstream muted
I (58640) DollVoice: local clip finished -> upstream resumed
I (58650) DollVoice: local clip playing -> upstream muted
I (58720) DollVoice: local clip finished -> upstream resumed
I (58730) DollVoice: local clip playing -> upstream muted
I (63580) DollVoice: local clip finished -> upstream resumed
I (63580) DollVoice: local clip playing -> upstream muted
I (69530) DollVoice: local clip finished -> upstream resumed
I (69540) DollVoice: local clip playing -> upstream muted
I (72680) DollVoice: local clip finished -> upstream resumed
I (119190) DollVoice: local clip playing -> upstream muted
I (120660) DollVoice: local clip finished -> upstream resumed
I (120660) DollVoice: local clip playing -> upstream muted
```

### A3a [FAIL]  IO13 肚子点 -> hand_1 / hand_2 轮播
- 说明：缺触摸行：touch: hand 2；缺播放行：hand_2.ogg
```
I (53320) esp_spot_s3: touch: hand 1
I (55800) DollVoice: play hand_1.ogg (13066 bytes)
```

### A3b [PASS]  IO14 脖子点 -> foot_1 / foot_2 轮播
```
I (58340) esp_spot_s3: touch: foot 1
I (58640) esp_spot_s3: touch: foot 2
I (58640) DollVoice: play foot_1.ogg (13502 bytes)
I (61500) DollVoice: play foot_1.ogg (13502 bytes)
I (58720) DollVoice: play foot_2.ogg (12340 bytes)
```

### A3c [PASS]  IO3 鼻子点短按 -> nose_1
```
I (38880) esp_spot_s3: touch: nose_1.ogg
I (39100) esp_spot_s3: touch: nose_1.ogg
I (39160) esp_spot_s3: touch: nose_1.ogg
I (42110) esp_spot_s3: touch: nose_1.ogg
I (119190) esp_spot_s3: touch: nose_1.ogg
I (120650) esp_spot_s3: touch: nose_1.ogg
I (39100) DollVoice: play nose_1.ogg (13207 bytes)
I (39160) DollVoice: play nose_1.ogg (13207 bytes)
I (39270) DollVoice: play nose_1.ogg (13207 bytes)
I (44640) DollVoice: play nose_1.ogg (13207 bytes)
I (119220) DollVoice: play nose_1.ogg (13207 bytes)
```

### A3d [未观察到]  IO3 鼻子点长按 -> nose_long
- 说明：动作窗口里没有 IO3 长按的记录（长按要按住约 2 秒）
- （没有可引用的原始行）

### A3e [PASS]  IO9 帽子点 -> hat_1
```
I (46670) esp_spot_s3: touch: hat_1.ogg
I (47190) esp_spot_s3: touch: hat_1.ogg
I (47190) DollVoice: play hat_1.ogg (17114 bytes)
I (51240) DollVoice: play hat_1.ogg (17114 bytes)
```

### A3f [PASS]  IO7 音乐点 -> bgm pad + bgm_N
```
I (63570) esp_spot_s3: touch: bgm pad
I (63570) DollVoice: bgm bgm_1.ogg requested (track 1/3; the player task streams it)
```

### A4 [PASS]  摇晃 -> 上行唤醒 -> 本地应答（本版口径：不播手势专属语音）
```
I (39100) esp_spot_s3: IMU push detected, direction=X-
I (68940) esp_spot_s3: IMU push detected, direction=X-
I (39200) Application: Wake word detected: ҉up
I (69040) Application: Wake word detected: ҉up
I (39840) DollVoice: play wake.ogg (6736 bytes)
I (70140) DollVoice: play wake.ogg (6736 bytes)
```

### A5 [FAIL]  云端对话（>> ASR / << 回复 + 本套音色后期）
- 说明：云端对话通了，但没看到本套音色的后期装配行（期望 voice=zh_male_yizhipiannan_uranus_bigtts）—— 云端人设/音色可能不是这一套
```
I (96460) Application: >> 讲一个圣诞故事吧
I (98110) Application: <<  好呀，你坐稳了，我给你讲一个平安夜的小故事。那天雪下得特别大，老木匠在窗台上发现一只冻得发抖的旧袜子，会说话，小声念叨着：今年的礼物，少了一件。老木匠翻了翻他的工具箱，翻出一枚早就磨得发亮的小铃铛，把它塞进了袜子里。要接着听后面铃铛去哪儿了吗？
```

### A6 [未观察到]  反向项：本地台词没漏成云端 ASR（应 0 条）
- 说明：本时间窗内云端一条 ASR 都没有（对话没发生）—— 没法证明静音生效，先让 A5 通过再看这条
- （没有可引用的原始行）

## 三、原始日志路径
- 开机日志（25s，含复位）：C:\AITOY\christmas-assets\touch-test-verify-20260929-114050.boot.log
- 动作窗口日志（90s，不复位）：C:\AITOY\christmas-assets\touch-test-verify-20260929-114050.action.log
- 云端日志（docker logs 同时间窗）：C:\AITOY\christmas-assets\touch-test-verify-20260929-114050.docker.log
- 本记录：C:\AITOY\christmas-assets\touch-test-verify-20260929-114050.md

## 四、验收动作表（照做一次就能复验）

| # | 动作 | 期望日志 |
|---|---|---|
| 1 | 说「圣诞老人」 | `Wake word detected` + `play wake.ogg (N bytes)` + 成对 `local clip playing -> upstream muted` / `finished -> upstream resumed` |
| 2 | IO13 肚子点 摸两下 | `touch: hand 1` / `touch: hand 2` + `play hand_1.ogg` / `hand_2.ogg` |
| 3 | IO14 脖子点 摸两下 | `touch: foot 1` / `touch: foot 2` + `play foot_1.ogg` / `foot_2.ogg` |
| 4 | IO3 鼻子点 短按 + 长按 | `touch: nose_1.ogg` / `touch: nose_long.ogg` |
| 5 | IO9 帽子点 摸一下 | `touch: hat_1.ogg` |
| 6 | IO7 音乐点 摸一下 | `touch: bgm pad` + `bgm bgm_N.ogg requested` |
| 7 | 摇一摇 | `IMU push detected, direction=` -> 上行唤醒 `Wake word detected` -> `play wake.ogg` |
| 8 | 唤醒后说「讲个圣诞故事」 | 串口 `>> <ASR>` / `<< <回复>`；云端 `[aitoy] 同源后期已装配 voice=` |
