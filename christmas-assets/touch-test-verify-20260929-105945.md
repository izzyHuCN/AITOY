# 玩偶触摸测试 · 自动验收记录

- 时间：2026-09-29 11:01:53
- 槽位：santa-zh
- 串口：COM7    设备 MAC：d0:cf:13:31:64:48
- MAC 来源：自动识别（tools\find-board-mac.ps1 从 USB 读）
- 固件：build-test（sdkconfig.console-test，CONFIG_ESP_SPOT_TOUCH_TEST_MAPPING=y）
- 动作窗口：11:00:22 ~ 11:01:52（90 秒）
- 汇总：PASS 1 ｜ FAIL 1 ｜ 未观察到 12（共 14 条）

## 一、结论总表

| 条目 | 判据 | 结论 |
|---|---|---|
| A0 | 云端绑定 = ag_santa_zh（SQL 回读） | [FAIL] |
| A1a | 资源包完整度（期望 16/16 clips + 3 bgm） | [未观察到] |
| A1b | 这跑的是测试映射固件（IO13=hand / IO14=foot） | [PASS] |
| A1c | 板子身份 = santa-zh，线路 = 自建智控台 | [未观察到] |
| A2 | 唤醒「圣诞老人」-> 本地 wake.ogg 完整播完 | [未观察到] |
| A3a | IO13 肚子点 -> hand_1 / hand_2 轮播 | [未观察到] |
| A3b | IO14 脖子点 -> foot_1 / foot_2 轮播 | [未观察到] |
| A3c | IO3 鼻子点短按 -> nose_1 | [未观察到] |
| A3d | IO3 鼻子点长按 -> nose_long | [未观察到] |
| A3e | IO9 帽子点 -> hat_1 | [未观察到] |
| A3f | IO7 音乐点 -> bgm pad + bgm_N | [未观察到] |
| A4 | 摇晃 -> 上行唤醒 -> 本地应答（本版口径：不播手势专属语音） | [未观察到] |
| A5 | 云端对话（>> ASR / << 回复 + 本套音色后期） | [未观察到] |
| A6 | 反向项：本地台词没漏成云端 ASR（应 0 条） | [未观察到] |

## 二、逐条证据（原始日志行）

### A0 [FAIL]  云端绑定 = ag_santa_zh（SQL 回读）
- 说明：ai_device 里没有 MAC=d0:cf:13:31:64:48 这一行（新板第一次跑就是这样）—— 先让板子配网 + 上电联网跑一次，云端才会自动给它建行；然后跑菜单第 15 项把绑定切到 ag_santa_zh
```
docker exec xiaozhi-esp32-server-db mysql ... -e "SELECT agent_id FROM ai_device WHERE mac_address='d0:cf:13:31:64:48'"
-> d0:cf:13:31:64:48  agent_id = 
```

### A1a [未观察到]  资源包完整度（期望 16/16 clips + 3 bgm）
- 说明：开机日志里没有「voice pack:」行 —— 板子没走到资源包那一步（头号原因：没配网，卡在配网模式）
- （没有可引用的原始行）

### A1b [PASS]  这跑的是测试映射固件（IO13=hand / IO14=foot）
```
W (1290) esp_spot_s3: TOUCH TEST MAPPING (belly pad IO13 -> hand_1/hand_2, neck pad IO14 -> foot_1/foot_2)
W (1300) esp_spot_s3: touch pads ready (test mapping): nose=IO3 hand=IO13 foot=IO14 hat=IO9 bgm=IO7 (threshold 0.06)
```

### A1c [未观察到]  板子身份 = santa-zh，线路 = 自建智控台
- 说明：开机日志里没有 CustomWakeWord 行 —— 板子没走到注册唤醒词那一步（日志显示板子在**配网模式**：它没有可用的 Wi-Fi，网络起不来就不会往下走）
- （没有可引用的原始行）

### A2 [未观察到]  唤醒「圣诞老人」-> 本地 wake.ogg 完整播完
- 说明：动作窗口里没抓到唤醒（说了吗？还是板子没在听？）
- （没有可引用的原始行）

### A3a [未观察到]  IO13 肚子点 -> hand_1 / hand_2 轮播
- 说明：动作窗口里没有 IO13 的记录（摸了吗？IO13 = 肚子点）
- （没有可引用的原始行）

### A3b [未观察到]  IO14 脖子点 -> foot_1 / foot_2 轮播
- 说明：动作窗口里没有 IO14 的记录（摸了吗？IO14 = 脖子点）
- （没有可引用的原始行）

### A3c [未观察到]  IO3 鼻子点短按 -> nose_1
- 说明：动作窗口里没有 IO3 短按的记录
- （没有可引用的原始行）

### A3d [未观察到]  IO3 鼻子点长按 -> nose_long
- 说明：动作窗口里没有 IO3 长按的记录（长按要按住约 2 秒）
- （没有可引用的原始行）

### A3e [未观察到]  IO9 帽子点 -> hat_1
- 说明：动作窗口里没有 IO9 的记录
- （没有可引用的原始行）

### A3f [未观察到]  IO7 音乐点 -> bgm pad + bgm_N
- 说明：动作窗口里没有 IO7 的记录（摸了吗？IO7 = 音乐点）
- （没有可引用的原始行）

### A4 [未观察到]  摇晃 -> 上行唤醒 -> 本地应答（本版口径：不播手势专属语音）
- 说明：动作窗口里没有摇晃的记录（摇了吗？）
- （没有可引用的原始行）

### A5 [未观察到]  云端对话（>> ASR / << 回复 + 本套音色后期）
- 说明：动作窗口里串口与云端都没有对话记录
- （没有可引用的原始行）

### A6 [未观察到]  反向项：本地台词没漏成云端 ASR（应 0 条）
- 说明：本时间窗内云端一条 ASR 都没有（对话没发生）—— 没法证明静音生效，先让 A5 通过再看这条
- （没有可引用的原始行）

## 三、原始日志路径
- 开机日志（25s，含复位）：C:\AITOY\christmas-assets\touch-test-verify-20260929-105945.boot.log
- 动作窗口日志（90s，不复位）：C:\AITOY\christmas-assets\touch-test-verify-20260929-105945.action.log
- 云端日志（docker logs 同时间窗）：C:\AITOY\christmas-assets\touch-test-verify-20260929-105945.docker.log
- 本记录：C:\AITOY\christmas-assets\touch-test-verify-20260929-105945.md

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
