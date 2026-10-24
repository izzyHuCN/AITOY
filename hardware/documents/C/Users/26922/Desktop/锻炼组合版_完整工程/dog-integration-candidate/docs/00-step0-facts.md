# 第 0 步核实报告（只读、未接板）

任务来源：发给机器狗Harness_灯光音频BGM接入_20261015.md（工作目录根，4072 B）；用户口径 m01545。
本报告只做只读核实，不改任何同事原件。所有事实带文件与行号；未验证项单列第 6 节。

## 0. 范围与硬边界（本任务全程遵守）

- 不烧录、不占串口、不接板；实测由板侧跑（用户执行）。
- 独立候选，不覆盖同事原件；每份原件逐文件 SHA 存档。
- 不改运动 / 调度 / 安全停止 / 归零 / 刹车 / 释放语义。
- 不碰 C:\AITOY。
- 每轮交：事实（带行号）+ 产出（路径 / SHA / 编译 exit）+ 未验证清单 + 下一执行单。

工程位置（下称 DROOT）：
C:\Users\26922\Desktop\锻炼组合版_完整工程\机械狗最终版_实体遥控与网页操控\机械狗最终版_实体遥控与网页操控\

---

## 1. 问题① 音频「放哪儿、谁播」

### 1.1 硬件事实（来自 epro2 原理图/PCB 解析）

主板文件 星优2代机械狗主板_2026-10-02.epro2（618167 B，SHA256 9f56e06d1fa0c763261436061ac3dc9ea1d85aa609db2f22264905451648d5b8）：

- U1 = ESP32-S3-WROOM-1U-N16R8 → 16 MB Flash + 8 MB OPI PSRAM（模组自带）。
- U2 = NS4168_C910588（I2S 功放），网络 BCLK / LRCLK / SDATA / CTRL。
- 元件表 157 项、net 表 196 条：**没有 SD / TF 卡座、没有外部 SPI-Flash、没有文件系统相关网络**。唯一存储介质就是 U1 自身。
  证据：evidence\mainboard\epru-components.tsv、epru-net-labels.tsv。
- 灯板接口 CN5 = LAIL-PHC2.0-4P（4 针 PH2.0）。

灯板文件 星优2代机械狗灯板_2026-10-02.epro2（133893 B，SHA256 adb0033eee2cd753b9e3a4f7a7ca41bc5f555d510926ea583b3d97d3449f8229）：

- LED1/LED2/LED3 = XL-5050RGBC-2812B-S（WS2812B 5050 RGB，三颗）；LED4 = TLCR5100（普通电源指示灯）。
- CN1 = LAIL-PHC2.0-4P（与主板 CN5 对接）；灯板 net 仅 +3V3 / +5V / GND / LED；丝印 LED+ / GND / I/O / B+。
- 结论：三颗可寻址灯串在一条数据链上，由主板 U1 GPIO10 经 CN5↔CN1 驱动。

### 1.2 固件现状（音频链路）

- 播放器 DROOT\ToyDogUnified\src\services\DogMedia.h（181 行）：
  - 引脚与常量 第 15-16 行：BCLK=42, WS=41, DATA=40, AMP_CTRL=39, LIGHT=10, LED_COUNT=3；SAMPLE_RATE=24000, VOLUME_PERCENT=35。
  - 音频来源只有一条：BLE 特征 RX（VoiceWire 0xB0 START / 0xB1 END / 0xB2 ABORT / 0xA0 DATA）→ 16 帧 PSRAM 队列（begin() 第 21-30 行）→ playback() 第 107-179 行 opus 解码（24 kHz）→ I2S 写。
  - **没有任何本地素材/文件系统概念**：无 LittleFS/SD/SPIFFS 读取代码。分区是 no_fs。
- 分区表 DROOT\ToyDogUnified\partitions.csv（4 MB 双 OTA，无文件系统）：
  nvs 0x9000/0x5000、otadata 0xe000/0x2000、app0 0x10000/0x1F0000、app1 0x200000/0x1F0000、coredump 0x3F0000/0x10000。
  → **0x400000 起的 12 MB 完全未分配**（16 MB 物理 Flash）。
- app 槽占用：编译实测 1550934 B / 2031616 B = 76%（同事 验证记录），**剩余约 469 KB**。
- 遥控器板（ToyDogRemote）分区是 16M Flash (3MB APP/9.9MB FATFS)（DROOT\使用说明.md），即遥控器侧有 9.9 MB FATFS 可用；但**没有大文件下发通道**：BLE RX 只传按键字节（BleService.h:93-102），语音通道是 VoiceWire（给云 TTS 用的单声道 Opus 流）。

### 1.3 素材体积与编码档位（由 audio-assets-candidate\scripts 的 voice-manifest.json / bgm-final-manifest.json 计算）

| 素材 | 条数 | 时长 | WAV 母版 |
|---|---|---|---|
| 语音 | 122 | 203.5 s | 27.96 MB |
| BGM | 17 | 193.4 s | 32.53 MB |
| 合计 | 139 | 396.9 s | 60.50 MB |

编码后体积（含容器开销前的裸码率估算）：

| 编码 | 全量 396.9 s | 仅 BGM 193.4 s |
|---|---|---|
| PCM16 48k mono | 36.34 MB | — |
| PCM16 24k mono | 18.17 MB | 8.85 MB |
| IMA ADPCM 24k 4bit | 4.54 MB | 2.21 MB |
| Opus 64 kbps | 3.18 MB | 1.48 MB |
| Opus 32 kbps | 1.59 MB | 0.74 MB |
| Opus 24 kbps | 1.19 MB | 0.56 MB |
| Opus 16 kbps | 0.79 MB | 0.37 MB |

推荐档位：语音 24 kbps（203.5 s ≈ 0.58 MiB）+ BGM 64 kbps（193.4 s ≈ 1.48 MiB）= **约 2.1 MiB**，另有 TOC/对齐开销 < 0.2 MiB。
参照：app 槽只剩 469 KB（装不下）；0x400000 以上有 12 MB 空闲。

### 1.4 四个方案对比

| 方案 | 做法 | 容量 | 需不需要串口刷写 | 主要代价 | 结论 |
|---|---|---|---|---|---|
| A 狗端数据分区 + 本地播放 | 新增 littlefs 数据分区（建议 8 MB @0x400000），狗端自己读文件播放 | 8 MB，实际用 ~2.3 MB | 需要一次（新分区表 + 镜像） | 分区表变更；需用户刷一次 | **推荐** |
| B 资产留遥控器、经 BLE 下发 | 复用 9.9 MB FATFS，狗端边收边播 | 9.9 MB | 不需要 | 遥控器必须在线；BLE 被语音/按键争用；2.1 MB 在 BLE 上要传约 2-5 分钟；断链即无声 | 备选（仅当不接受分区变更） |
| C 编译进 app 槽 | 素材做进固件 | 469 KB ≈ 24 kbps×156 s 或 16 kbps×234 s | 不需要 | 装不下 17 条 BGM；每加素材都要重编重刷 | 仅作最小兜底（如 3-5 条提示音） |
| D PSRAM 缓存 | 8 MB PSRAM 掉电丢失，上电经 WiFi/BLE 灌入 | 8 MB 但易失 | 不需要 | 每次上电重灌；WiFi 与运动互锁（RobotDog.h:31/33）→ 只能空闲期灌；实现最复杂 | 不推荐 |

方案 A 详细规格（拟）：partitions.csv 在 coredump 之后追加
littlefs,data,spiffs,0x400000,0x800000（8 MB），0xC00000-0x1000000 留 4 MB 余量。
- 双 OTA 槽（app0/app1）与 nvs/otadata/coredump 全部不动；OTA 只写 app 槽，不触碰数据分区。
- 但**首次分区表变更必须用串口刷写一次**（用户操作；我们只交付候选文件与步骤）。
- 本机有 mklittlefs 4.0.2（Arduino15\packages\esp32\tools\mklittlefs\4.0.2-db0513a\mklittlefs.exe）→ 文件系统镜像可在本机离线生成。

---

## 2. 问题② GPIO10 灯光现状

硬件：三颗 WS2812B（5050，XL-5050RGBC-2812B-S）串在 GPIO10，见 1.1。

固件（DROOT\ToyDogUnified\src\services\DogMedia.h）：

- 第 15 行 LIGHT=10、LED_COUNT=3；第 20 行构造 Adafruit_NeoPixel(3, 10, NEO_GRB + NEO_KHZ800)。
- 第 21-30 行 begin()：pixels.begin() / clear() / show()。
- 第 37-40 行 consumeCommand(byte)：**只认字符 "c"**（BLE RX 单字节），命中则 ++lightPending。
- 第 43-56 行 update(uploading)：把 lightPending 累加进 lightMode =（lightMode + changes）% 4，并立刻 pixels.show()（仅当颜色变化）。
  模式：0 = 全灭；1 = 三颗 (30,30,30) 白光；2 = 三颗 (0,30,30) 青光；3 = 每 600 ms 只有一颗单通道亮、轮换。
- 调用点：DROOT\ToyDogUnified\src\app\RobotDog.h 第 69 行 dogMedia.update(ota.isUploading())（loop 内，每圈调用）。
- 结论：今天是「整条灯带一个颜色 + 一个 4 态占位循环」；没有"每颗灯独立语义"，也没有任何状态/对话/动作联动。要按用户口径做「状态 + 对话 + 动作」三类联动，需要新增独立的灯光引擎（无 delay、非阻塞），把现有 4 态降级为"手动/兜底模式"，并保持按 "c" 的既有语义可用。

---

## 3. 问题③ 35% 音量：确切位置与作用域

- 常量定义：DogMedia.h 第 16 行 VOLUME_PERCENT = 35（与 SAMPLE_RATE = 24000 同一行）。
- 唯一应用点：DogMedia.h 第 167 行
  stereo[2*i] = stereo[2*i+1] = int16_t(int32_t(mono[i]) * DogMediaConfig::VOLUME_PERCENT / 100);
  即解码后、写 I2S 前的一次整数缩放；对 mono 与左右两声道同时生效。
- 作用域：**所有经 BLE 云 TTS 送入 playback() 的音频**（当前唯一音频路径）。
- 重要结论：
  1) 现有代码里**不存在**"BGM 音量"——BGM 尚无播放路径，所以"BGM 现在也是 35%"这个说法在固件层面不成立；
  2) 用户口径「只降 BGM、其它音量不改」→ 必须把单一常量拆成多条独立增益路径：
     - 云 TTS 保持 35%（同事现值，不动其语义）；
     - 本地语音（22 条动作结束句 + 系统口播）单独一条（建议 100%，素材已归一化到 -18 LUFS）；
     - BGM 单独一条（建议 40%，素材 -20 LUFS，可现场调）。
  3) 位置要参数化（按来源选增益），而不是继续硬编码一个常量。
- 素材响度事实（audio-assets-candidate 交付）：语音/提示响度 -18 LUFS、真峰值上限 -1.5 dBTP；BGM -20 LUFS。→ 本地两条路径的相对差主要是"设计意图"，不是削顶问题。

---

## 4. 任务 C 需要的接口事实（事件源，只读）

DROOT\ToyDogUnified\src\app\ActionManager.h：

- 状态机 10 态（名表 第 349-351 行）：BOOT_RESET, IDLE, WAIT_WIFI_OFF, RESET_BEFORE, RUNNING, RESET_AFTER, OTA_MODE, FAULT, RELEASED, MANUAL_BRAKE。
- 公开只读接口 第 300-311 行：phase() / getState() / activeAction() / queuedCount()。
- 输入入口 handle(const InputEvent&) 第 67 行起：
  - RELEASE 第 119-125 行 → stopCurrent + releaseAllHardware + Released；
  - BRAKE 第 126-132 行 → stopCurrent + brakeAllHardware + ManualBrake；
  - OTA 第 133-138 行；
  - **STOP（急停）第 139-142 行 → stopCurrent + requestBefore(nullptr, ResetReason::Interrupted)**；
  - RESET 第 143-146 行 → stopCurrent + requestBefore(nullptr, ResetReason::User)；
  - 动作键 第 150-178 行：同键入队（159-172），异键 stopCurrent + requestBefore（176-178）。
  - 速度键 第 105-118 行只调 current->adjustSpeed()，不产生动作起止。
- 动作正常完成：第 256-263 行（current->isFinished() → brakeAllHardware → requestReset(AfterAction) → AfterReset）。
- 故障：第 252-255 行（action reported fault）+ fail() 第 435-445 行（faults.raise(reason) + Fault 态 + 开 OTA 窗口）。
- 取消：stopCurrent() 第 390-401 行（控制台打印 "CANCEL action=%s V%u"）。
- **没有观察者/回调**：BGM 与灯光引擎只能每 loop 轮询 getState()/activeAction()，自己判"动作开始 / 正常完成 / 取消 / 急停 / 故障"。
- 互锁与安全事实（不改）：RobotDog.h 第 31-33 行 WiFi 关才允许运动；OtaService.h 第 197/223 行上传窗口抑制音频；DogMedia.h 第 43-56 行 uploading 时丢弃音频并 abort。

补充（音频路径语义，供任务 A 复用而不冲突）：
- BleService.h 第 93-102 行：RX 每字节先给 dogMedia.consumeCommand()，命中即消费；否则当按键喂输入。→ 我们新增的本地播放不得改动这条顺序。
- VoiceWire.h：UUID 6E400004-B5A3-F393-E0A9-E50E24DCCA9E、START 0xB0 / END 0xB1 / ABORT 0xB2 / DATA 0xA0、MAX_OPUS 1275、HEADER 9、Assembler 要求同 session 且 offset 连续（>500 ms 判死）。
- 遥控器上行 Opus：VoiceBridge.cpp 第 160 行 opus_encoder_create(16000,1,VOIP)、第 162 行 OPUS_SET_BITRATE(16000)；狗端解码固定 24 kHz（DogMedia.h:109）。→ 本地素材按 24 kHz mono 编码可复用同一条解码/I2S 路径。

---

## 5. 本机工具链（能否交付"编译 exit"）

| 项 | 状态 |
|---|---|
| arduino-cli | **有**：C:\Arduino\arduino配置\ArduinoIDE\resources\app\lib\backend\resources\arduino-cli.exe（1.5.1，37742888 B）；不在 PATH |
| esp32 core | 有：esp32:esp32 3.3.11（与同事一致，Arduino15 = C:\Users\26922\AppData\Local\Arduino15） |
| 编译器 | 有：esp-x32 2601、esp32s3-libs 3.3.11 |
| esptool | 有：5.3.1（Arduino15\packages\esp32\tools\esptool_py\5.3.1\esptool.exe） |
| mklittlefs | 有：4.0.2-db0513a |
| ffmpeg + libopus | 有：D:\app\ffmpeg-2026-09-17-...\bin\ffmpeg.exe（-encoders 含 libopus） |
| 第三方库 | DROOT\依赖库\ 自带源码（Adafruit_NeoPixel-1.15.5 / ArduinoJson-7.4.3 / esp32_opus_arduino-master / WebSockets-2.7.2），用 --libraries 指向它编译，不装进用户库目录 |

- 同事脚本 DROOT\tools\build_final_firmware.py 第 13 行找 arduino-cli 的回退路径 D:/Arduino-setup/... **本机不存在**；我们用自己的路径调用。
- 基线复现编译（同事原件、零改动）已在本机执行，结果见 5.1。

### 5.1 基线编译复现（已成功，证据留档）

同事原件**零改动**，用本机工具链编译并复现：

- 命令（候选工具 tools\build_dog.ps1 封装）：
  arduino-cli compile --fqbn esp32:esp32:esp32s3:FlashSize=16M,PSRAM=opi,CDCOnBoot=default,PartitionScheme=no_fs
    --libraries DROOT\依赖库 --build-path D:\toydog-build\baseline\build --output-dir D:\toydog-build\baseline\out DROOT\ToyDogUnified
- 结果：**EXIT=0**
  Sketch uses 1551030 bytes (76%) of program storage space. Maximum is 2031616 bytes.
  Global variables use 125624 bytes (38%) of dynamic memory, leaving 202056 bytes for local variables. Maximum is 327680 bytes.
- 产物（evidence\baseline-artifacts\，含 compile.log）：
  ToyDogUnified.ino.bin 1551184 B / bootloader 19968 B / partitions 3072 B / merged 16777216 B / elf 18845860 B / map 26863137 B。
- 与同事 已编译固件\机械狗\ 逐项对比（SHA256）：

| 产物 | 同事 | 本机 | 结论 |
|---|---|---|---|
| bootloader.bin | 31b3c1be45dc5a76 | 31b3c1be45dc5a76 | **完全相同** |
| partitions.bin | 6d574ef034d3df9c | 6d574ef034d3df9c | **完全相同**（分区方案可复现） |
| app .bin | 1551088 B / 41034c99734037a8 | 1551184 B / 61de43a19ea856f6 | 差 96 B：构建路径字符串被编入固件，属路径长度差异，功能等价 |
| merged.bin | 16777216 B | 16777216 B | 同尺寸（内容随 app 变化） |

- 已知坑（记录在案，后续所有构建遵守）：**构建路径与产物路径必须 ASCII**。
  第一次用中文路径（...\dog-integration-candidate\evidence\baseline-build）时，编译全部通过但链接失败：
  ld.exe: cannot open output file C:\Users\26922\Desktop\<中文目录>\dog-integration-candidate\evidence\baseline-build/ToyDogUnified.ino.elf: No such file or directory
  → 改用 D:\toydog-build\... 后 EXIT=0。因此候选工具 tools\build_dog.ps1 默认把构建目录放在 D:\toydog-build。

- 结论：**本机可独立编译并复现同事的狗端固件**，"每轮交编译 exit" 可兑现。

---

## 6. 未验证清单（不假装已验证）

1. ~~本机能否复现同事基线编译~~ 已解决（见 5.1：EXIT=0，bootloader 与 partitions 字节级一致；app 差 96 B 属构建路径字符串差异）。
2. 硬件实测项（必须板侧）：喇叭实际响度/音量刻度、I2S 是否左右声道等效、WS2812 三颗的物理顺序与颜色映射、灯板供电裕量（BGM 期间电流）。
3. LittleFS 分区首次刷写流程（用户执行）：新分区表 + 文件系统镜像的串口命令与风险。
4. 云 TTS 下行帧长是否 ≤ 现有 2880 样本上限（若超出，只能在候选副本里提高上限，属改动本身要报告）。
5. 本地播放与云 TTS 同时到达时的混音/让位策略实际听感（需板侧验证）。
6. 素材响度 -18/-20 LUFS 与 35% 云 TTS 的相对关系（无实测前只给默认值与可调旋钮）。

---

## 7. 待用户决策（3 项，附建议默认）

- D1 载体方案：A（狗端 8 MB LittleFS 数据分区，推荐） / B（遥控器 FATFS + BLE 下发） / C（塞进 app 槽，仅最小集） / D（PSRAM 灌入）。
- D2 编译方式：允许把 DROOT\ToyDogUnified 复制一份到候选目录（原件零改动、逐文件 SHA 存证），在副本上加我们的文件并编译。推荐允许。
- D3 音量默认：云 TTS 35%（不动）+ 本地语音 100% + BGM 40%，三个都能一键改。推荐采用。

若 D1-D3 无异议，按建议默认执行；下一执行单见第 8 节。

---

## 8. 下一执行单（A / B / C，产出均为候选）

A. 音频接入（对应任务 A）
   - A1 编码链：tools\encode_assets.py（ffmpeg，24 kHz mono，语音 24 kbps、BGM 64 kbps，60 ms 帧）→ 可复现、带 SHA 与体积表。
   - A2 资产容器：dog-assets 二进制 + TOC（id / offset / bytes / 时长），离线校验脚本。
   - A3 本地播放引擎（候选副本内新增，不动同事文件语义）：LocalAudio.h —— 从 LittleFS 流式读 Opus → 复用 opus 解码 → 与 BLE 语音共用一条 I2S 写路径（软件混音）。
   - A4 两条独立音量路径：VOLUME_PERCENT 保持 35% 用于云 TTS；新增本地语音 / BGM 两条增益常量，第 167 行改为按来源选增益。
   - A5 与云 TTS 不冲突：语音优先、BGM 让位（ducking），断流回退。

B. 灯光（对应任务 B）
   - B1 行为清单提案（状态 / 对话 / 动作三类，含优先级与冲突规则），逐条给出可离线验证的时序。
   - B2 LightEngine.h：非阻塞、无 delay，模式表驱动；保留 "c" 手动语义。
   - B3 离线验证：PC 端 Python 重放器（同一张表 + 同一套时序）输出灯效时间线，逐帧对比。

C. BGM / 语音编排（对应任务 C）
   - C1 事件桥：轮询 ActionManager（getState/activeAction）+ 记录上次状态 → 事件：动作开始 / 正常完成 / 取消 / 急停 / 故障 / 空闲。
   - C2 编排表：直接由 audio-assets-candidate 的 actions-audio-map.csv 生成（不手抄），含 bgm_start_event / bgm_stop_event / bgm_sync_policy。
   - C3 离线重放：模拟一串输入序列，断言事件与音轨选择；输出对账表。

每项完成后按硬边界交：事实 + 产出（路径 / SHA / 编译 exit）+ 未验证清单 + 下一执行单。
