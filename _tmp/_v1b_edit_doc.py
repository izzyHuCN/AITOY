# -*- coding: utf-8 -*-
# Append the "定稿口径" section (9) to C:\AITOY\触摸灵敏度调试.md (UTF-8 no BOM, LF).
import sys

p = r'C:\AITOY\触摸灵敏度调试.md'
raw = open(p, 'rb').read()
t = raw.decode('utf-8')

section = """
---

## 9. 定稿口径（2026-09-29 深夜，真机定稿：v1b）

真机上把三个问题一次问清，回答就是这份文档的"最终口径"。**以后想改，先看这一节。**

| 旋钮 | 原始值 | v2（太猛，已否） | v1（触摸完美 / 摇晃太钝） | **v1b（定稿，本次）** |
| --- | --- | --- | --- | --- |
| 触摸阈值 `DOLL_TOUCH_THRESHOLD` | 0.060 | 0.035 | 0.050 | **0.050（不动，用户："恰到好处"）** |
| `CONFIG_ESP_SPOT_PUSH_THRESHOLD_MG` | 150 | 300 | 200 | **180**（0.15g -> 0.18g） |
| `CONFIG_ESP_SPOT_PUSH_MIN_HOLD_MS` | 40 | 80 | 50 | **45** |
| `CONFIG_ESP_SPOT_PUSH_GYRO_GATE_DPS` | 60 | 40 | 55 | **58** |
| `CONFIG_ESP_SPOT_IMU_PUSH_COOLDOWN_MS` | 1000 | 3000 | 1500 | **1200** |
| `CONFIG_ESP_SPOT_SHAKE_THRESHOLD_MG` | 1800 | 2500 | 2000 | **1900** |
| `CONFIG_ESP_SPOT_SHAKE_MIN_PEAKS` | 3 | 4 | 3 | **3（不动）** |
| `CONFIG_ESP_SPOT_SHAKE_COOLDOWN_MS` | 600 | 1500 | 600 | **700** |
| 第 1 层播放音量 `CONFIG_ESP_SPOT_OUTPUT_VOLUME` | 70 | 70 | 70 | **100（拉满，pin=1）** |

**意图**：摇晃"比一开始（原始值）只低一点"。所以除"峰数"外每个旋钮都取在原始值与 v1 之间、
且**只比原始值动一点点**（0.15g->0.18g 是 +0.03g，不是 v2 的翻倍）。触摸与音量一个数字都没往回调。

**触摸 0.050 就是 v1 的值**：所以 v1b / v1 / loud 三份 bin 的 `threshold=` / `milli=` 完全一样，
开机日志只能靠 `sens level 9`（v1b）区分（v1 = 7，loud = 1）。

### 9.1 音量：三层旋钮，本次只动了第 1 层

| 层 | 是什么 | 在哪 | 本次动作 |
| --- | --- | --- | --- |
| 第 1 层 | 0~100 的播放音量电平（上报给服务器的 `volume`；MCP 工具 `self.audio_speaker.set_volume` 写的也是它），存 NVS `audio`/`output_volume` | 开机日志 `audio volume: <N> / 100 (codec gain -3.6dB, source ...)`；Kconfig `ESP_SPOT_OUTPUT_VOLUME` / `_PIN`（`config.h` 折成 `DOLL_OUTPUT_VOLUME`），实现 `main\\audio\\audio_codec.cc` | **70 -> 100，并且 pin=1**（开机压过设备里记着的旧 70） |
| 第 2 层 | codec/功放的模拟基准（ES8311 `pa_voltage=5.0V` / `codec_dac_voltage=3.3V` -> 固定 **-3.6 dB**） | `main\\audio\\codecs\\es8311_audio_codec.cc` | **不动**（要动就是改硬件基准，风险另算） |
| 第 3 层 | 音频文件自身的响度（单遍 loudnorm **-18 LUFS**，TP -1.5 dBTP） | `doll-voice\\make-pack-tts.ps1` | **不动**（本地与云端同源后期；单改会让两边不一致，还要重渲 2160 条） |
| 物理上限 | 8Ω/1W 喇叭 + 腔体 | 硬件 | 不属软件可调 |

第 1 层 100 是什么概念：`100` = 曲线上的 0 dB，减去第 2 层的固定 -3.6 dB 后，
ES8311 的 DAC 音量寄存器拿到 **+3.6 dB**（约 `0xC6`）—— 已经超过 0 dB，
即最顶上那 7 档（约 93~100）是"DAC 增益大于 1"的区间。素材的 -1.5 dBTP 头寸够抵消，
但**如果听到破音，就把第 1 层回退到 93 左右（= DAC 0 dB）**，那是"不失真的最大"。

### 9.2 想再微调，该动哪一项

| 想要 | 动哪一项 | 怎么动（只改一处，然后重编 + 重验） |
| --- | --- | --- |
| 触摸**更灵** | 阈值（唯一主旋钮） | 第 15 项 -> 4（当场填 0.030~0.060，例如 0.045），它会生成 `sdkconfig.console-test-custom`（底子 = v1b）并编到 `build-test-custom\\`；或改 `main\\Kconfig.projbuild` 的 `ESP_SPOT_TOUCH_THRESHOLD_MILLI` 后重编 v1b |
| 触摸**更钝** | 同上，往 0.055 / 0.060 走 | 同上（上限 0.060 = 生产基线） |
| **更响** | 只剩第 2 层（硬件基准） | 第 1 层已经 100 顶格。要更响得改 ES8311 的 pa/dac 基准电压或换喇叭/腔体 —— 会改变音质与失真特性，需单独评估 |
| **摇晃更容易唤醒** | `ESP_SPOT_PUSH_THRESHOLD_MG` 180 -> 170（往原始 150 靠） | 改 `sdkconfig.console-test-v1b` 一个数 + `build-test-sens.bat` 里 v1b 块的 `set PUSHMG=`（两处一起改，`tools\\check-touch-levels.ps1` 会对账），重编 `build-test-sens.bat v1b` |
| **摇晃更不容易唤醒** | 先动 `ESP_SPOT_IMU_PUSH_COOLDOWN_MS`（1200 -> 1500/2000，只影响两次唤醒的最小间隔，最安全），再动阈值 180 -> 190/200 | 同上 |
| **只是"拿起来"会醒** | `ESP_SPOT_PUSH_GYRO_GATE_DPS` 58 -> 55（回到 v1）/ 50 | 同上（拿起来一定伴随转动，门限越低越不容易误判成推挤） |

改任何档位值的**规矩**（别跳过）：
1. 刻度/档位住在一份真源 `C:\\AITOY\\tools\\touch-levels.txt`；改档位就改它 + 对应的 sdkconfig + `build-test-sens.bat` 里的档位块。
2. 跑 `powershell -NoProfile -ExecutionPolicy Bypass -File C:\\AITOY\\tools\\check-touch-levels.ps1`
   （它会把真源 / 菜单 / build-test-sens.bat / 各 sdkconfig / 读数固件 / 已编的 bin 一起对账，不一致就报错）。
3. 重编那一档：`build-test-sens.bat v1b`（编完自检 5 条：档位值、阈值串、测试映射、**7 个摇晃旋钮整行**、**播放音量 `audio volume:` + `volume default=100 pin=1`**）。

### 9.3 定稿档怎么用（操作顺序）

1. **菜单第 15 项** -> 直接回车（= 7 = v1b 定稿档）-> 它会打印本次档位 + 阈值 + **播放音量**，
   把选择写进 `C:\\AITOY\\_tmp\\touch-level.txt`（含 `volume=100` / `volume_pin=1`），
   然后烧固件（`build-test-sens.bat v1b`）+ santa-zh 资源包 + 绑 `ag_santa_zh` + 身份卡。
2. **上壳前摸五个点**：IO13 肚子 / IO14 脖子 / IO3 鼻子（短+长）/ IO9 帽子 / IO7 音乐；
   顺手摇一下（明显摇该醒，拿起来/轻轻碰不该醒）；听音量是不是够响。
3. **菜单第 16 项**（自动验收）：抓开机 + 90 秒动作日志，逐条判 A0~A6；
   **A1d 只按阈值数值判**（期望 0.050 vs 日志实测 0.050，容差 0.001），
   同时把 `motion desense`（7 个摇晃旋钮）与 `audio volume`（第 1 层实测音量）
   原文抄进验收记录 —— **这两样只记录、不参与 PASS/FAIL**（音量小不判失败）。

### 9.4 定稿档改到哪几个文件（速查）

| 文件 | 改了什么 |
| --- | --- |
| `esp-spot\\example\\xiaozhi_wakeword_up\\sdkconfig.console-test-v1b` | **新增**：v1b 的配置（阈值 50 / sens 9 / 摇晃 180-45-58-1900-3-700-1200 / 音量 100 + pin） |
| `build-test-sens.bat` | 新增 `v1b` 档位块；每个档位块补齐 7 个摇晃旋钮与 `set VOLUME/VOLPIN`；自检 4/5 改成**整行**验 7 个摇晃值、自检 5/5 加验 `audio volume:` |
| `tools\\touch-levels.txt` | 加 `7\\|v1b\\|0.050\\|0.05\\|9\\|build-test-v1b\\|sdkconfig.console-test-v1b\\|FINAL ...` 一行 + 定稿说明 |
| `tools\\check-touch-levels.ps1` | 新增"第 1 层播放音量"对账（build-test-sens.bat 的 `set VOLUME/VOLPIN` vs 该档 sdkconfig）；第 15 项记录的 `volume=` 也一起查 |
| `ESP-Spot测试菜单.bat` | 第 15 项默认档 1(v1) -> **7(v1b)**；新增 `:level_volume` 读该档 sdkconfig 的音量并写进 `_tmp\\touch-level.txt`；4 号"自定义阈值"的底子 v1 -> **v1b**；15/16/14 项文字同步 |
| `tools\\touch-test-verify.ps1`（第 16 项） | 读 `_tmp\\touch-level.txt` 的 `volume=`/`volume_pin=`，验收记录里写"期望音量 vs 日志实测音量"（只记录）；缺档位时的内置默认档 v1 -> **v1b** |
| `C:\\AITOY\\触摸灵敏度调试.md` | 本节（第 9 节） |
"""

if not t.endswith('\n'):
    t += '\n'
t = t + section
open(p, 'wb').write(t.encode('utf-8'))
print('doc appended, %d -> %d bytes' % (len(raw), len(t.encode('utf-8'))))
