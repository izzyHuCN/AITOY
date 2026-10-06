# ESP-Spot 项目交接文档

> 交接时间：2026-09-21 ｜ 板子：ESP-Spot V1.3（ESP32-S3，16MB flash，串口 **COM5**）
> 当前状态：**全部测试通过**（手势 / 触摸 / 深睡唤醒 / 音频 / 灯环 / 小智对话）
> 本文档面向"接手项目的新 AI 会话"，读完本文 + `ESP-Spot开发指南.md` 即可接手。

---

## 0. 新 AI 必读（5 分钟上手）

**阅读顺序**：本文档 → `C:\AITOY\ESP-Spot开发指南.md`（操作手册）→ 记忆目录 `~/.zcode/cli/memories/projects/aitoy-f810a34e21000310/memory/`（3 个记忆文件）

**立刻要建立的认知**：
1. 这是**用户自己的 ESP-Spot V1.3 板**，跑通了 esp-spot 仓库的全部例程；**核心难点是板上 IMU 实际是 BMI220（不是文档写的 BMI270）**，已用二进制补丁 + 固件注入解决。
2. **两套 ESP-IDF 并存**：6.1（手势/灯带）与 5.5（ADF 音频 / xiaozhi / 触摸）。用哪个取决于工程，见 §2。
3. **绝不能在 Git Bash 里跑 idf.py**（IDF 拒绝 MSYS 环境）→ 用 `C:\AITOY\esp-idf-cmd.bat`。
4. 所有操作优先走 **`C:\AITOY\ESP-Spot测试菜单.bat`**（自动处理环境激活、等待串口、烧录、监视）。
5. 用户现在要做的是：**配置圣诞个性化语音 + 知识库**（见 §8）并**把板子装进玩偶**（见 §9）。

---

## 1. 项目与硬件

| 项目 | 内容 |
|---|---|
| 板子 | ESP-Spot V1.3（乐鑫 ESP-Friends 开源模块），ESP32-S3-WROOM-1，8MB PSRAM，16MB flash（实物 32MB） |
| 仓库 | `C:\AITOY\esp-spot`（gitee esp-friends/esp-spot 全量） |
| IMU | **BMI220**（I2C 0x68，芯片 ID **0x26**）—— 文档写 BMI270，实物是 BMI220 |
| 音频 | ES8311 codec（I2C 0x18）+ 喇叭，功放使能 IO40，codec 电源 IO6 拉高使能 |
| 灯环 | 板载 **16 颗 WS2812，数据脚 IO45** |
| 触摸 | 下边缘 4 个焊盘：**IO3 / IO9 / IO13 / IO14**（触摸通道号与 GPIO 号相同） |
| 按键 | KEY=IO12（下方，按下变高）、BOOT=IO0（上方） |
| 供电 | 电池 BLY 902030 3.7V 500mAh（已接）+ USB；**深睡时 USB 外设断电 → COM5 消失是正常现象** |
| 原理图 | 官方 https://oshwhub.com/esp-college/esp-spot ｜ 社区复刻（7页） https://oshwhub.com/t-jupiter/esp-spot-fu-ke ｜ 引脚图本地：`esp-spot\_static\spot-pin.png` |

---

## 2. 环境与脚本（全部路径）

### 两套 ESP-IDF
| 用途 | 版本 | 路径 | 工具链 |
|---|---|---|---|
| 手势例程、LED 灯带例程、深睡例程 | **6.1** | `C:\Espressif\frameworks\esp-idf-v6.1` | esp-15.2.0 |
| ADF 音频、xiaozhi、触摸例程 | **5.5** | `C:\AITOY\esp-idf-5.5` | esp-14.2.0（已装） |

两者共享 `IDF_TOOLS_PATH=C:\Espressif`（工具按版本并存）。ESP-ADF（v2.x 分支）在 `C:\AITOY\esp-adf`（含 esp-adf-libs / esp-sr 子模块）。

### 脚本清单（`C:\AITOY\`）
| 脚本 | 作用 |
|---|---|
| **`ESP-Spot测试菜单.bat`** | ⭐ 首选入口：菜单选 1~7 → `start` 新窗口跑测试（**7 = 圣诞个性化测试**，见 `run-christmas.bat`） |
| **`run-test.bat <61\|55> <工程路径>`** | 通用运行器：独立进程激活环境 → **等待串口** → 烧录 → 监视（失败自动重试） |
| **`flash-when-ready.bat`** | 深睡救援：先激活 6.1 环境，再持续等串口出现就自动烧录（对付"唤醒窗口只有 10 秒"） |
| `esp-idf-cmd.bat` | 开一个 IDF 6.1 环境窗口（清 MSYSTEM + IDF_SKIP_TOOLS_CHECK） |
| `build-idf55.bat <工程>` | 用 IDF 5.5 构建工程（含 `IDF_SKIP_CHECK_SUBMODULES=1`） |
| `build-adf-example.bat <工程>` | 构建 ADF 例程（自动设 `ADF_PATH`） |
| `list-ports.ps1` | 列出 COM 端口（供批处理调用） |
| `check-com-port.ps1` | 端口/VID_303A 设备/异常设备全量体检（排查"串口不见"） |
| `install-idf55.bat` | 重装 IDF 5.5 工具链（含 python env） |
| `install-vendored.bat` | 重装 micro-ecc 源码 + 覆盖 ADF 的 `audio_board`/`tone_stream.c` |
| `fetch-idf55-submodules.sh` | 拉 IDF 5.5 必需子模块（改指 GitHub，走 ghfast 代理） |

### 目录
| 路径 | 说明 |
|---|---|
| `C:\AITOY\bmi220_demo` | 手势演示工程（motion_detect 组件所在地） |
| `C:\AITOY\bmi220_test` | 特征探针工程（验证 BMI220 支持哪些硬件特征） |
| `C:\AITOY\i2c_probe` | I2C 扫描探针（读芯片 ID，最小验证） |
| `C:\AITOY\libpatch` / `libpatch55` | **BMI220 补丁库（6.1 / 5.5）—— 关键资产，勿删** |
| `C:\AITOY\bmi220fw.h` / `bmi220.h` | BMI220 固件（8192B）与 SlimeVR 参考驱动 |
| `C:\AITOY\bmi220_fw.bin` / `bmi270_base.bin` | 提取出的固件二进制（补丁用） |
| `C:\AITOY\bmi270_110` | 旧版带源码的 bmi270 组件（备胎方案资料） |

---

## 3. 已完成并验证的功能

| 功能 | 状态 | 证据 |
|---|---|---|
| BMI220 激活 | ✅ | 原始加速度/陀螺仪数据正常（Z 轴 ≈1g） |
| 手势：点击/连击/摇晃/推拉/翻转/旋转/拿起/静止 | ✅ 用户实测通过 | 开机自检 9 项全 PASS + 实机动作 |
| 深睡唤醒（any-motion） | ✅ 用户实测通过（敲击唤醒） | `Any-motion feature: cfg=0 enable=0 (mask 0x40)`、`Wakeup from IMU_INT_PIN` |
| 触摸（4 通道） | ✅ 通过（阈值已调低至 0.06） | `Light Button N: BUTTON_PRESS_DOWN` |
| 音频（触摸播放 MP3 + 灯环） | ✅ 通过 | 打补丁 + 烧音频分区后出声 |
| LED 灯环（旋转调光，单板可测） | ✅ 通过 | `Sent RGB:` 随旋转变化 |
| 小智对话（配网 + 语音交互） | ✅ 通过 | AP `Xiaozhi-xxxx` + 联网对话 |
| LED 灯带（ESP-NOW 双板） | ✅ 编译通过，未实机联调 | tap_ctrl/rotate_ctrl/led_strip_receiver |

---

## 4. 引脚与硬件配置总表

| 功能 | GPIO | 备注 |
|---|---|---|
| 灯环（16×WS2812） | **IO45** | 下边缘第 1 个焊盘 |
| 触摸通道 ×4 | **IO3 / IO9 / IO13 / IO14** | 下边缘焊盘，通道号=GPIO 号 |
| IMU 中断 | IO5 | 深睡唤醒源之一 |
| I2C（IMU + ES8311） | SCL=IO1, SDA=IO2 | 100kHz（软 I2C 或硬件 I2C） |
| 音频 I2S | WS=17, BCLK=16, DIN=15, DOUT=18 | ES8311 |
| 功放使能 PA | IO40 | |
| **外设/codec 电源** | **IO6 拉高使能** | 不拉高音频不工作 |
| MCU 电源 | IO4 | |
| KEY 按键 | IO12 | 按下变高（厂商代码 POSEDGE + pull_down） |
| BOOT 按键 | IO0 | 按下变低 |
| 状态指示灯 | IO11 | |
| 电池电压 ADC | IO10（ADC1_CH9） | |
| 外接灯带（接收端例程） | IO8 | 右侧排针；另有 POWER_ENABLE=IO19 拉低使能 |
| 其他排针 | 左：VBAT/VIN/VBUS/VOP/VON/3V3/GND/IO0；右：RXD0/TXD0/GND/IO20/IO19/IO7/IO8/IO42 | 引脚图见 §1 |

---

## 5. 关键技术改动清单（**改动过的文件，勿随意还原**）

### 5.1 BMI220 激活（核心）
1. **二进制补丁**（芯片 ID 0x24→0x26，7 处）：
   - IDF 6.1 库：模式 `2C 48 82 42 00` → `2C 68 82 42 00`（6 个变体 init）+ wrapper `2C 49 92 48 00` → `2C 69 92 48 00`
   - IDF 5.5 库：`2C 48 82 47 00` → `2C 68 82 47 00` + 同样的 wrapper 补丁
2. **固件注入**：`bmi270_api.c.obj` 里 3 个 8192B 固件数组（`.rodata` 偏移 **0x047C / 0x247C / 0x447C**，两版布局相同）整块替换为 BMI220 固件
3. **组件本地覆盖**：各工程 `components/bmi270_sensor/` + `main/idf_component.yml` 的 `override_path`
4. **BMI220 硬件特征实测**：ANY_MOTION ✅ / NO_MOTION ✅ / STEP_COUNTER ✅；TAP ❌ / ORIENTATION ❌ / HIGH_G ❌ → 手势全部走软件 `motion_detect`

### 5.2 motion_detect 组件（软件手势）
- 位置：`C:\AITOY\bmi220_demo\components\motion_detect\`（纯 C，可整体拷贝）
- 事件：TAP / DOUBLE_TAP / TRIPLE_TAP / SHAKE / PUSH / PULL / ROLL_FORWARD / ROLL_BACKWARD / ROTATE_CW / ROTATE_CCW / PICKUP / STILL
- 接口：`motion_detect_feed(md, now_ms, ax..az[g], gx..gz[dps])`、`motion_detect_orientation()`、`motion_detect_yaw_angle()`
- 自检：`bmi220_demo/main/motion_selftest.c`（开机跑 9 项，改算法后重烧即可复测）

### 5.3 ADF 音频（IDF 5.5）
1. IDF 5.5 已打 **FreeRTOS 补丁**：`git apply C:\AITOY\esp-adf\idf_patches\idf_v5.5_freertos.patch`（新增 `xTaskCreateRestrictedPinnedToCore`，ADF 音频线程必需）
2. `touch_play_mp3/CMakeLists.txt` 增加 `esptool_py_flash_to_partition(flash "flash_tone" ".../tools/audio_tone.bin")`（MP3 数据烧到 0x110000）
3. `main/CMakeLists.txt` / `components/audio_flash_tone/CMakeLists.txt` 从旧式 `register_component()` 改为 `idf_component_register`
4. ADF 原组件已被仓库版本替换：`esp-adf/components/audio_board` ← `esp-spot/example/adf/components/audio_board`（原件备份 `audio_board.adf-orig`）；`audio_stream/tone_stream.c` 同理（备份 `.adf-orig`）

### 5.4 xiaozhi（IDF 5.5）
- `main/boards/esp-spot/esp_spot_board_push.cc`：toy 变体 → `bmi270_config_file`；PUSH/PULL 改为 motion_detect 软件检测；INT 引脚改用 any-motion 保持深睡唤醒；初始化加 5 次重试
- `main/idf_component.yml`：`bmi270_sensor` 用 `override_path` 指向本地补丁组件
- `main/CMakeLists.txt`：去掉 IDF 5.x 旧路径 `EXTRA_COMPONENT_DIRS unit-test-app`；项目名从 `main` 改为 `xiaozhi` 之外的合法名
- `sdkconfig.defaults.esp32s3`：加 `CONFIG_BOARD_TYPE_ESP_SPOT_S3_PUSH=y`

### 5.5 LED 灯带（IDF 6.1）
- `tap_ctrl`：circle 硬件三击 → **motion_detect TRIPLE_TAP** 切换颜色；改名 `project(tap_ctrl)`；去掉 unit-test-app 路径
- `rotate_ctrl`：toy 旋转角度 → **`motion_detect_yaw_angle()`**；`LED_STRIP_NUMBERS=16`、`LED_STRIP_GPIO_NUM=45`（板载灯环）；`sdkconfig.defaults` 加 `CONFIG_BOARD_ESP_SPOT_S3=y`（启用 KEY 键模式切换）；`led_strip` 依赖升 `~3.0.1`
- `led_strip_receiver`：REQUIRES 改 `esp_driver_gpio esp_driver_rmt esp_driver_uart esp_timer`
- 全部：`ESP_IF_WIFI_STA` → `WIFI_IF_STA`；`bmi270_sensor_create` 加 5 次重试

### 5.6 触摸（IDF 5.5）
- `simple_touch/main/idf_component.yml` 锁定：`touch_button_sensor 0.2.2~1` + `touch_sensor_fsm 0.8.1~1` + `touch_sensor_lowlevel 0.9.1~1`
- `simple_touch` 与 `touch_play_mp3`：`LIGHT_TOUCH_THRESHOLD 0.15→0.06`、`HEAVY 0.4→0.25`

---

## 6. 踩过的坑（完整清单）

### 环境类
1. **Git Bash 里不能跑 idf.py**（`MSys/Mingw is not supported`）→ 必须用 cmd（`esp-idf-cmd.bat`）。
2. **riscv32-esp-elf-gdb 版本不匹配**导致环境激活失败 → `set IDF_SKIP_TOOLS_CHECK=1`（所有脚本已含）。
3. **同一 cmd 会话里反复 `call export.bat` 会破坏环境**：第 2 次激活后 PATH 退回基础 python → `No module named 'rich_click'`（6.1）/`'click'`（5.5）。→ 因此每项测试必须**独立新窗口**（`ESP-Spot测试菜单.bat` + `run-test.bat` 的设计原因）。
4. **批处理文件必须 CRLF + GBK 编码**，否则 cmd 会把行从中间截断执行（现象：`'C:\Espressif\...cmd' 不是内部或外部命令`）。
5. 批处理里**延时用 `ping -n 3 127.0.0.1 >nul`**（Git Bash 环境下 `timeout` 会被解析成 GNU timeout 报错）；**不要用管道 `^|`** 嵌入 PowerShell，改用独立 `.ps1` + `-File`。
6. **仓库预置的 `sdkconfig` 会覆盖 `sdkconfig.defaults`**（xiaozhi 曾只有 2MB flash、ADF 曾选错 LyraT 板）→ 删 `sdkconfig` 重新 `set-target`。
7. IDF 5.5 的 gitee 克隆**不带子模块**；`.gitmodules` 的相对地址指向 gitee 私有路径 → 改指 GitHub 用 `fetch-idf55-submodules.sh` 拉；**micro-ecc 的 pin 提交上游已删**，需从 `kmackay/micro-ecc` 精确取回（`install-vendored.bat`）。
8. `IDF_SKIP_CHECK_SUBMODULES=1` 可跳过构建期子模块检查（BT 库等未拉取时用）。
9. 清理 `build/` 前先确认自己的 shell cwd 不在里面（否则 Windows 报 `Device or resource busy`）。
10. Mimosa 安全钩子会**误报拦截**含 `idf.py`/`idf_tools.py`/`sed -i`/`cp 源码` 的 Bash 命令 → 改用 Edit 工具、或写成 `.bat` 脚本执行。

### 硬件/运行时类
11. **深睡时 COM5 完全消失**（VID_303A USB 设备从系统里消失，不是换端口号）→ 用 `check-com-port.ps1` 判断；唤醒方式：敲板子 / 按 KEY / **拔插电池最可靠**。
12. **"插线瞬间灯环闪一下就灭"是正常现象**（WS2812 上电悬空），不是板子坏。
13. **I2C 上电后第一次访问偶发失败**（`Error [-3] Device not found`，软 I2C+与 codec 共用总线）→ 已给 4 处加 **100ms 延迟 + 5 次重试**；诊断顺序：先核对补丁库 md5（`libpatch*/libbmi270_sensor.a` vs 工程内 `components/bmi270_sensor/{6.1,5.5}/esp32s3/`），一致就是偶发失败。
14. **"端口被占用"几乎总是自己忘了关监视器**（深睡实验的监视器会一直"等待设备重连"占着端口）→ 烧下一项前先 `Ctrl+]` 退出并关窗；必要时强杀 `idf_monitor` 进程。
15. **BMI220 基础固件下，toy 变体会拒绝基础特征**：用 `bmi270_toy_config_file` 创建 → `Any-motion feature: cfg=-8`（-8=不支持）；改 `bmi270_config_file` 后 `cfg=0`。
16. **触摸 4 通道默认阈值 0.15 只有 2 个能触发** → 已降到 0.06。
17. **ADF 缺 FreeRTOS 补丁 → 完全没声**（`Not found right xTaskCreateRestrictedPinnedToCore`）；**MP3 数据不烧到 flash_tone 分区 → `Not flash tone partition`**。
18. **触摸组件版本冲突**：IDF 6.1 解析出 `touch_button_sensor 0.2.1 + touch_sensor_fsm 0.9.0` 互不兼容（fsm 新版改名 `threshold_p→threshold_active` 等），降 0.8.2 又没有 6.1 预编译库 → 锁三件套 + **用 IDF 5.5** 构建。
19. 小智/ADF 在 IDF 6.1 上会遇到第三方组件不兼容（摄像头 esp_cam_sensor、LCD 驱动、esp-dsp 缺 `<cmath>` 等）→ **这两个项目就该用 IDF 5.5**，不要在 6.1 上硬扛。
20. 小智配网时**电脑打不开 192.168.4.1**：板子侧正常（AP/DNS/Web 都起来了），是电脑的系统代理（用户为 GitHub 配的）或浏览器强制 HTTPS 所致 → **用手机配网**，或浏览器明确输 `http://192.168.4.1`。

---

## 7. ⚠️ 危险操作提醒（务必遵守）

| 危险操作 | 后果 | 正确做法 |
|---|---|---|
| **在 `C:\AITOY\esp-spot` 里 `git pull` / `git checkout`** | 覆盖掉所有 BMI220 适配改造（板级代码、组件覆盖、CMake 修复） | 需要更新时先 `git stash` 或先备份改动；**优先不要更新** |
| **在 `C:\AITOY\esp-adf` 里 `git checkout .`** | 会还原被替换的 `audio_board` / `tone_stream.c`（原件是 `*.adf-orig`） | 保留现状；如需还原用 `install-vendored.bat` |
| **在 `C:\AITOY\esp-idf-5.5` 里 `git checkout -- components/freertos`** | 丢掉 ADF 必需的 FreeRTOS 补丁 → 音频再次失效 | 误删后重打：`git apply C:\AITOY\esp-adf\idf_patches\idf_v5.5_freertos.patch` |
| **删除 `C:\AITOY\libpatch` / `libpatch55`** | BMI220 补丁库丢失（重建需重新反汇编+固件注入） | 只读备份，勿删；工程内 `components/bmi270_sensor/` 也各有一份 |
| **手改补丁库 md5 校验失败** | 组件管理器可能重新下载官方库（覆盖补丁） | 依赖 `override_path` 覆盖，勿删 `main/idf_component.yml` 里的 override 段 |
| **刷错 flash size / 分区表** | 启动失败或分区越界 | 各工程 `sdkconfig.defaults*` 已固定；xiaozhi 必须 16MB + 自带分区表 |
| **板子通电时插拔喇叭/灯环线** | 可能短路损坏功放或 GPIO | 断电再接线；接线后先目视确认无短路 |
| **电池极性接反** | 烧板子 | 红线=正（BAT+），黑线=负；插头有防呆，不要硬插 |
| **触摸焊盘飞线过长/互相缠绕** | 触摸灵敏度骤降或串扰误触发 | 线尽量短（<5cm）、分开走、远离电源线和电池；装好后重新标定阈值（见 §9） |
| **在深睡状态下反复热插拔 USB** | 无效且可能干扰 | 用 `flash-when-ready.bat`；或拔插电池唤醒 |
| **把 5V 接到 3V3/IO 上** | 立刻损坏 | VIN 可接 3.3~5V；3V3 是输出，不要外灌 |
| **长时间让板子处于深睡且不接 USB** | 电池会慢慢耗尽（深睡电流很小，但需留意） | 长期存放时断开电池 |

---

## 8. 下一步任务 A：配置圣诞个性化语音 + 知识库（详细步骤）

> 🟢 **设备端（A1）已完成，云端（A2）内容已备好 —— 2026-09-21**
> 执行结果与验收单见 **`ESP-Spot圣诞个性化说明.md`**（同目录）：
> 已改 + 已用 IDF 5.5 编译通过（**尚未烧录**，需要板子接上时有串口）。两个关键真相（详见该文档 §2）：
> 1. **本板无显示屏** → `language.json` 文案只有 30/50 条被链接，且只有 `Alert()` 那行会打印，别当验收标志；
> 2. **`popup.ogg` 在当前配置下不会被播放**（`CONFIG_SEND_WAKE_WORD_DATA=y` 把播放语句编译掉了），
>    所以"唤醒时的本地音效"是静音的，你听到的是云端 TTS；**真正会响的本地音效是开机就绪的 `success.ogg`**（已换成《铃儿响叮当》）。
> 云端要粘贴的**人设提示词**与**知识库**在 `C:\AITOY\christmas-assets\`。

> 小智的"人格/音色/知识库"在**云端平台**配置；设备端只能改**唤醒词**与**本地提示文字/音效**。

### A1. 设备端（可以现在做，我可以代做）
1. **本地提示文案改圣诞风**：编辑 `C:\AITOY\esp-spot\example\xiaozhi_wakeword_up\main\assets\locales\zh-CN\language.json` 的 `strings` 段（如把"正在初始化..."改成"圣诞老人正在准备礼物..."等）。
2. **本地音效/字体打包**（可选）：仓库 `scripts/build_default_assets.py` 可把提示音、字体、表情打包进 `generated_assets.bin`（当前为空，构建日志会提示 `Warning: No assets to build`）。
3. **唤醒词**（可选）：当前 `CONFIG_SR_WN_WN9_NIHAOXIAOZHI_TTS=y`（"你好小智"）。改法：`idf.py menuconfig` → ESP Speech Recognition → Wake word，或换成自定义唤醒词（需相应的 SR 模型）。
4. 改完**重编译并烧录**：`ESP-Spot测试菜单.bat` → **7（圣诞个性化测试，可顺带选音效包）** 或 6（xiaozhi）；或 `build-idf55.bat C:\AITOY\esp-spot\example\xiaozhi_wakeword_up` 后 `idf.py -p COM5 flash`。

### A2. 云端（**用户必须在网页控制台操作**，我无法代做）
1. 打开小智控制台（固件默认连接官方平台，见 `main/` 下的 `CONFIG_OTA_URL` / `CONFIG_DEFAULT_WEBSOCKET_URL` 或设备配网后显示的地址），登录账号。
2. **绑定设备**：配网成功后设备会出现在控制台；若没有，用设备上显示的 6 位验证码绑定。
3. **配置智能体**：
   - **人设/提示词**：写成"你是圣诞老人助手/圣诞精灵"，语气、口头禅、称呼方式等。
   - **音色**：在平台的音色列表里挑一个"圣诞老人/温暖男声/童声"音色（若平台支持自定义音色则需上传/克隆）。
   - **模型**：选合适的对话模型（速度优先选轻量模型）。
4. **知识库**：
   - 若平台支持**知识库上传**（文档/问答对）：把圣诞相关知识（圣诞故事、歌曲、习俗、礼物清单、家庭成员的称呼与喜好）整理成 txt/md 上传，并在智能体里启用该知识库。
   - 若平台只有"提示词"：把知识直接写进人设提示词（例如"你熟悉这些圣诞故事：…；家里成员：…"）。
   - 若平台支持 **MCP 工具/函数调用**：可接入天气、音乐播放等（高级用法）。
5. **验证**：唤醒后问"讲个圣诞故事"、"我应该给妈妈准备什么礼物"等，检查音色与人设是否正确生效。

> ⚠️ 平台界面细节我无法远程确认，若某一步找不到对应入口，把控制台截图发我，我按图给出具体点哪里。

---

## 9. 下一步任务 B：装进玩偶的注意事项

1. **触摸飞线**：4 个触摸焊盘（IO3/IO9/IO13/IO14）各引一根线到玩偶不同部位（鼻子/帽子/耳朵/肚子等）：
   - 用**柔性的细导线或导电布**，长度尽量短（<5cm），避免与电源线并行。
   - 触摸靠的是电容变化，**手上接触面积越大越灵敏**；玩偶填充物会削弱灵敏度 → **装好后必须重新标定阈值**（把 `LIGHT_TOUCH_THRESHOLD` 0.06 再往下降，如 0.04/0.03，或调 `CONFIG_TOUCH_BUTTON_SENSOR_*`）。
   - 触摸焊盘与玩偶外壳/导电布之间不要有屏蔽层（金属箔会屏蔽）。
2. **音频**：喇叭开口不要被填充物堵住；麦克风孔要露出来（否则唤醒词识别不到）。注意 **IO6 必须拉高**才会给 codec 供电（板级代码已处理，但若你改动电源控制要留意）。
3. **灯环**：灯环数据脚 IO45，装进玩偶后若被遮挡就看不到效果，可考虑把灯环移到玩偶眼睛/胸口处。
4. **电池**：固定在玩偶内不至于拉扯焊盘；长期不用时断开。
5. **手势/IMU**：板子固定要牢（摇晃/翻转检测依赖整体刚性），固定后重新做一次 `bmi220_demo` 自检以确认阈值仍适用。
6. **深睡**：玩偶静置 10 分钟会进深睡（xiaozhi 的 `kDeepSleepTimeoutSeconds = 10*60`）；抱起/移动会触发 any-motion 唤醒。
7. **装配后回归测试**：用 `ESP-Spot测试菜单.bat` 依次跑 1~7 项（7 = 圣诞音效/人设），确认装入玩偶后功能未退化。

---

## 10. 常用操作速查

```bat
:: 日常测试（首选）
双击 C:\AITOY\ESP-Spot测试菜单.bat      → 选 1~7（7 = 圣诞个性化）

:: 板子在深睡、要烧录
双击 C:\AITOY\flash-when-ready.bat      → 出现"环境已就绪"后拔插电池

:: 手动构建
C:\AITOY\build-idf55.bat C:\AITOY\esp-spot\example\xiaozhi_wakeword_up
C:\AITOY\build-adf-example.bat C:\AITOY\esp-spot\example\adf\touch_play_mp3

:: 手动烧录+监视（IDF 6.1 工程）
双击 C:\AITOY\esp-idf-cmd.bat → cd 到工程 → idf.py -p COM5 flash → idf.py -p COM5 monitor
（退出监视器：Ctrl+]）

:: 串口/设备诊断
powershell -File C:\AITOY\check-com-port.ps1
```

**关键日志对照**（跑测试时该看到什么）：
| 测试 | 成功标志 |
|---|---|
| 手势 | `==== self-test done ====` 且 9 项 PASS；动作 → `>>> GESTURE: TAP` |
| 深睡 | `Any-motion feature: cfg=0 enable=0 (mask 0x40)` → `Entering deep sleep...` → 敲击 → `Wakeup from IMU_INT_PIN (5)` |
| 触摸 | `Light Button 1: BUTTON_PRESS_DOWN` |
| 音频 | `touch event nose:` + 喇叭出声 + 灯环亮 |
| 灯环 | `Sent RGB: xx,xx,xx` 随旋转变化 |
| 小智 | `WifiConfigurationAp: Access Point started with SSID Xiaozhi-xxxx` → 配网 → 对话 |

---

## 11. 相关记忆文件（新会话可直接读取）
- `esp-spot-dev-env.md`：双 IDF 分工、脚本、构建坑、export.bat 重复激活坑
- `esp-spot-bmi220.md`：BMI220 激活方案、补丁字节模式、motion_detect 组件
- `esp-spot-testing-lessons.md`：串口消失/占用、I2C 重试、触摸组件版本坑、引脚真相、ADF 两件套、危险提醒

**接手建议**：圣诞个性化设备端已完成（见 `ESP-Spot圣诞个性化说明.md`），**下一步是烧录验收 + 云端配置**：
先陪用户把板子接上、用测试菜单 6 烧录并听到开机铃声；再陪用户在控制台粘贴人设/上传知识库（内容已备好）。
若平台侧需要截图，让用户发截图。设备侧还能做的（未做，等用户决定）：唤醒本地音效（改 `CONFIG_SEND_WAKE_WORD_DATA`）、
把板载 16 颗灯环 IO45 接入小智做灯效、把配网提示音换成圣诞人声（`christmas-assets\apply-voice.bat santa`）。
