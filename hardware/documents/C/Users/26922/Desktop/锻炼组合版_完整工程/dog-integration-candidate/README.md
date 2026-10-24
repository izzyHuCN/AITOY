# dog-integration-candidate（狗端 灯光 / 音频 / BGM 接入 · 独立候选）

来源任务：发给机器狗Harness_灯光音频BGM接入_20261015.md（工作目录根）+ 用户口径。
本目录是**独立候选**：不覆盖、不修改同事原件；所有改动只发生在本目录内。

## 硬边界（全程）
- 不烧录、不占串口、不接板（实测由板侧跑）。
- 同事原件零改动：逐文件 SHA 见 evidence/original-droot-sha256sums.txt（1020 个文件 / 183244081 B）。
- 不改运动 / 调度 / 安全停止 / 归零 / 刹车 / 释放语义。
- 不碰 C:\AITOY。
- 每轮交：事实（带行号）+ 产出（路径 / SHA / 编译 exit）+ 未验证清单 + 下一执行单。

## 目录
- docs/       报告与执行单（00-step0-facts.md = 第 0 步只读核实报告）
- evidence/   只读证据与留档（SHA 清单、基线编译产物与日志、epro2 解析表）
- firmware/   固件候选（ToyDogUnified 副本 + 新增文件；原件不动）
- tools/      候选工具（build_dog.ps1 构建助手、inventory_sha256.py SHA 清单）

## 关键事实速查
- 狗端：ESP32-S3-WROOM-1U-N16R8（16 MB Flash / 8 MB OPI PSRAM）；U2 = NS4168 I2S 功放；GPIO42/41/40/39 = BCLK/WS/DATA/AMP_CTRL；GPIO10 = 3 颗 WS2812B（灯板 LED1-3 = XL-5050RGBC-2812B-S，LED4 为电源灯）。
- 主板上没有 SD / TF / 外部 Flash；存储只能是 U1 内部 16 MB Flash（或易失的 PSRAM）。
- 现有分区（DROOT\ToyDogUnified\partitions.csv）：nvs 0x9000/0x5000、otadata 0xe000/0x2000、app0 0x10000/0x1F0000、app1 0x200000/0x1F0000、coredump 0x3F0000/0x10000；**0x400000 起 12 MB 未分配**；app 槽剩约 469 KB。
- 音频现况：唯一音频路径 = BLE VoiceWire（UUID 6E400004-...）→ 16 帧 PSRAM 队列 → Opus(24 kHz) 解码 → I2S；音量唯一常量 DogMedia.h:16 VOLUME_PERCENT=35，唯一应用点 DogMedia.h:167。BGM 目前**没有任何播放路径**。
- 灯光现况：DogMedia.h:37-40 只认 BLE 字符 "c"，update() 第 43-56 行把 lightPending 累加成 lightMode=(n)%4（0 灭 / 1 白 / 2 青 / 3 单通道轮换 600ms）。
- 事件源：ActionManager.h 无观察者机制；只能轮询 getState()/activeAction()。正常完成 256-263、故障 252-255 与 fail() 435-445、取消 stopCurrent() 390-401、急停 STOP 139-142。

## 本机工具链
- arduino-cli 1.5.1：C:\Arduino\arduino配置\ArduinoIDE\resources\app\lib\backend\resources\arduino-cli.exe（不在 PATH）
- esp32 core 3.3.11、esp-x32 2601、esptool 5.3.1、mklittlefs 4.0.2（均在 C:\Users\26922\AppData\Local\Arduino15\packages\esp32\tools）
- ffmpeg（含 libopus）：D:\app\ffmpeg-2026-09-17-...\bin\ffmpeg.exe
- **构建路径必须 ASCII**：D:\toydog-build（中文路径会让 ld 写 .elf 失败）

## 复现基线编译
pwsh -File tools\build_dog.ps1 -Sketch "<DROOT>\ToyDogUnified" -Libraries "<DROOT>\依赖库" -Name baseline -Artifacts "<本目录>\evidence\baseline-artifacts"
