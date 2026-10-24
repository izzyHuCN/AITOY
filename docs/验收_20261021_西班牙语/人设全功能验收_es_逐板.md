# 人设全功能验收流程 · es（西班牙语）· 逐板

> 用法：同一张表对每一块板跑一遍。中文版见 `验收_20261019_人设全功能\人设全功能验收_zh_rabbit_r26.md`，
> 编号（P/N/V/L/T/M/K/R/S）与中文版一致，便于三语横向对照。

## 0. 前置条件

- [ ] 板子已过**自检五项**：`PSRAM_TEST=PASS`、`CODEC_I2C=ESP_OK (0x18)`、`CODEC_ID=83/11/01`、`PA40_TEST=PASS`、`MIC_TEST=PASS`
- [ ] MAC 已加进云端白名单：`bash /tmp/add_target_mac.sh <mac>`（音乐/新闻/天气/路由四个补丁按 MAC 放行）
- [ ] 语音包是**本次重录**的 `<role>-es-assets.bin`（响度 I=-10，含 5 段西语应答音）
- [ ] 绑定到 `ag_<role>_es`（**不是** `_en`！西语和英语共用固件，靠绑定区分语言）

## 1. 烧录（六段，西语 = 英文固件 + 西语包）

```
0x0        build-rabbit_r26\bootloader\bootloader.bin
0x8000     build-rabbit_r26\partition_table\partition-table.bin
0x9000     C:\Users\26922\AIToyEvidence\newboards_20261018\68ee8f607738\nvs-network.bin
0xd000     build-rabbit_r26\ota_data_initial.bin
0x20000    build-en-<tag>\xiaozhi.bin          ← 西语复用英文固件
0x800000   C:\AITOY\doll-voice\packs\<role>-es-assets.bin
```

一键：`powershell -File C:\AITOY\tools\flash-es-board.ps1 -Role <role> -Tag <tag> -Port COMx -Bind -Flash`

## 2. 开机与电源（P）

| # | 动作 | 期望 |
|---|---|---|
| P1 | 上电 | `led=IO8 x8`、`LED ring self-test done`（红绿蓝白） |
| P2 | 0.8s 内 | 本地问候出声（西语 `boot.ogg`） |
| P3 | 3–5s | `Switch-on auto wake` → `STATE: listening` |
| P4 | 短按 KEY | 唤醒/打断；`speaking` 里短按→停 |
| P5 | 长按 3s | 关机（灯灭、断流） |

## 3. 网络、OTA 与绑定（N）

| # | 动作 | 期望 |
|---|---|---|
| N1 | 开机 | `wifi:connected with Symbo-Launchpad`、`Got IP: 192.168.0.x` |
| N2 | 绑定后 | `WS Session ID: …` → `STATE: listening` |
| N3 | 断网重连 | 60s 内自动恢复；不进配网模式 |
| N4 | 会话配置 | `private_voice: es_female_*`、`language: es-*` |

## 4. 语音交互（V）

| # | 说 | 期望 |
|---|---|---|
| V1 | `Hola` | 西语应答，`speaking` |
| V2 | `¿Qué hora es?` | 给出时间 |
| V3 | `¿Cómo estás?` | 人设口吻 |
| V4 | 打断（KEY） | 立即停 |

## 5. 灯圈（L）——离线（不连云）与云端对话各测一遍

| # | 说 | 期望 | 偏重 |
|---|---|---|---|
| L1 | `enciende las luces` | 环亮 | 两次都要过 |
| L2 | `apaga las luces` | 环灭 | 两次 |
| L3 | `luz roja` / `verde` / `azul` | 对应颜色 | 两次 |
| L4 | `parpadea tres veces` | 闪 3 下 | 本次新增 |
| L5 | `respira` | 呼吸 | |
| L6 | `arcoiris` | 彩虹呼吸 | |
| L7 | `dos colores` | 分区双色 | |
| L8 | 云端对话中喊 L1 | 仍生效（本地口令窗口） | 重点 |

## 6. 触摸与体感（T）

| # | 动作 | 期望 |
|---|---|---|
| T1–T4 | 四个触点各摸一次 | 各自播放本角色西语触摸词 |
| T5 | 摇晃 | 播 `wake.ogg`（A 版）；B 版随机播触摸词/BGM |
| T6 | 推/拉 | 对应动作音 |
| T7 | 音乐播放中摸触点 | 云端口令窗口内不串音 |

## 7. 音乐（M）

| # | 说 | 期望 |
|---|---|---|
| M1 | `pon algo de jazz` | 西语开场白 → 放歌 |
| M2 | `quiero algo animado` | 轻快曲风（本次修好） |
| M3 | `pon una cancion triste` | 伤感曲风 |
| M4 | `pausa` | 3s 内停 |
| M5 | 停后再说 | 会话仍在 listening（不退出） |
| M6 | `otra cancion` | 下一首 |

## 8. 新闻 / 天气 / 工具（K）

| # | 说 | 期望 |
|---|---|---|
| K1 | `dime las noticias` | `De France 24: …` 西语播报（本次新增） |
| K2 | 再问一次 | 走缓存，1s 内开口 |
| K3 | `¿Qué tiempo hace?` | 天气（沿用现有西语路径） |
| K4 | `¿Cuánto es 12 por 8?` | 计算 |

## 9. 人设与语言（R）

| # | 检查 | 期望 |
|---|---|---|
| R1 | 唤醒词 | `christmas <role>`（西语沿用英文唤醒词） |
| R2 | 人设口吻 | 与 `ai_agent.ag_<role>_es` 的 prompt 一致 |
| R3 | 应答音 | 4 句西语随机（`¿Mm? / ¿Eh? / Te escucho / ¿Qué pasa?`） |
| R4 | 有没有蹦中文 | **不能出现**（验 `_tr()` 覆盖） |

## 10. 稳定性（S）

| # | 动作 | 期望 |
|---|---|---|
| S1 | 连续 10 轮对话 | 无 panic、无断连 |
| S2 | 连续 5 首歌 | 不卡死 |
| S3 | 静置 5 分钟 | 进 idle，不重启 |
| S4 | 重启 3 次 | 每次都能连上、能唤醒 |

## 11. 判定规则

- **一票否决**：无声音 / 咪头不拾音 / 灯环不亮 / 连不上云 / 蹦中文 / 重启循环
- 其余项允许「偶发一次」，重测通过即算过；同一项连续 3 次失败 → 不合格

## 12. 结果总表

| MAC | 角色 | P | N | V | L | T | M | K | R | S | 结论 |
|---|---|---|---|---|---|---|---|---|---|---|---|
| | | | | | | | | | | | |
