# ESP-Spot 圣诞个性化改造说明（设备端已完成 + 云端待办）

> 完成时间：2026-09-21 ｜ 工程：`C:\AITOY\esp-spot\example\xiaozhi_wakeword_up`（IDF 5.5）
> 对应交接文档 **§8 任务 A（圣诞个性化语音 + 知识库）**；本文件是它的执行结果与验收单。
> 编译状态：**已用 IDF 5.5 构建通过**（`xiaozhi.bin` 0x232970 字节，应用分区还剩 44%）。
> ⚠️ **尚未烧录到板子**——板子在深睡、串口会消失，烧录需要你插一次板子（步骤见 §3）。

---

## 0. 一句话结论

设备端"能听到"的圣诞化已经做完并编入固件：**开机就绪时会响起《铃儿响叮当》的钟琴声**；
本地提示文案已全部改成圣诞风；配网提示音还准备了可选的**中文圣诞语音包**（一键切换）。
但**真正决定"圣诞个性化语音"听感的仍然是云端**（人设／音色／知识库）——
我已经把可直接粘贴的**人设提示词**和**知识库**写好放在 `C:\AITOY\christmas-assets\`，你只要复制进控制台。

---

## 1. 改动清单（文件级，全部可回滚）

| # | 文件 | 改动 | 备份位置 |
|---|---|---|---|
| 1 | `main/assets/locales/zh-CN/language.json` | 49 条本地提示文案改成圣诞风（"正在初始化…"→"圣诞老人正在准备礼物…"），并补上原本缺的中文 `CONNECTION_SUCCESSFUL`（原来会回退成英文 "Connection Successful"） | 原文件未动过，可直接按仓库版本还原 |
| 1b | （同上，说明） | 本板无显示屏：这些文案只有 30/50 条被链接进固件，且只有 `Alert()` 那条路会打印（详见 §2.1）。`CONNECTION_SUCCESSFUL` 在本板上**未被引用**，属预防性修正 | — |
| 2 | `main/assets/lang_config.h` | 由 `language.json` **自动生成**（我手动跑了一次 `gen_lang.py`，构建时也会自动重生成） | 同上 |
| 3 | `main/assets/common/success.ogg` | 开机就绪提示音：原 1.03s 提示音 → **1.98s《铃儿响叮当》钟琴动机** | `christmas-assets\original\success.ogg` |
| 4 | `main/assets/common/popup.ogg` | 唤醒提示音：原 0.49s → **0.55s 雪橇铃两音上行**（⚠️ 当前配置下**不会播放**，见 §2） | `christmas-assets\original\popup.ogg` |
| 5 | `C:\AITOY\rebuild-idf55.bat` | **新增**：不带 `set-target` 的增量重建脚本（原 `build-idf55.bat` 每次都 `set-target`，会删掉 `sdkconfig` 并用 `sdkconfig.defaults` 重建） | 新增文件，可删 |
| 6 | `sdkconfig.bak-christmas` | 构建前的 `sdkconfig` 备份（构建后校验为**逐字节一致**，配置没有被改动） | — |
| 7 | `C:\AITOY\christmas-assets\` | **新增**：音效合成/校验脚本、可选语音包、人设与知识库文档（清单见 §9） | 新增目录，可删 |

**没有改动**：`sdkconfig`、分区表、`idf_component.yml`、板级代码（`boards/esp-spot/`）、BMI220 补丁库、ADF 相关一切。

---

## 2. ⚠️ 关键真相：这台板子**能听到什么、听不到什么**

这一节很重要，决定了"改了到底有没有效果"。三条结论都有实测/固件证据。

### 2.1 本地文案：在**这台板子上几乎看不到**

ESP-Spot 没有 LCD，`Board::GetDisplay()` 返回 `NoDisplay`（`main/boards/common/board.cc:56`）。
实测结论（用 `xtensa-esp32s3-elf-nm` + 在 `xiaozhi.elf` 里搜字符串得到的硬证据）：

- **只有 30/50 条文案被链接进固件**；剩下 20 条（如 `INITIALIZING`、`CONNECTION_SUCCESSFUL`、
  `BATTERY_*`、`HELLO_MY_FRIEND`）只被 LCD/OLED 显示屏代码引用，本板不用显示屏，
  链接器把这些函数连同字符串一起丢掉了 —— **连日志里都不会出现**。
- 被链接的那 30 条里，走 `display->SetStatus()` 的（`STANDBY`/`LISTENING`/`SPEAKING` 等）
  在本板上是空操作，**也不输出**。
- **真正能在串口看到圣诞文案的只有 `Application::Alert()` 这一条路**：
  `Alert()` 自己会打一行 `ESP_LOGW(TAG, "Alert [%s] %s: %s", ...)`。
  所以出错/升级/配网时，日志会变成例如：
  ```
  W (12345) Application: Alert [circle_xmark] 糟糕: 发送失败，请检查网络
  ```
  （`ERROR` 已从"错误"改成"糟糕"；`OTA_UPGRADE`→"OTA 升级"、`UPGRADING`→"正在升级系统..."）

→ 也就是说：**改 `language.json` 的价值在于"日志贴主题 + 将来换带屏的板子立即生效"**，
  不要指望孩子能"看到"文字。**孩子能"听到"的东西在 §2.2 / §2.3。**

### 2.2 唤醒时的本地提示音**被编译排除了**

`main/application.cc:638-648` 是这样的：

```c
#if CONFIG_SEND_WAKE_WORD_DATA
        ... 把唤醒词音频发给服务器 ...
#else
        audio_service_.PlaySound(Lang::Sounds::OGG_POPUP);   // ← 只有这个分支才播唤醒音
#endif
```

本项目 `sdkconfig` 里 `CONFIG_SEND_WAKE_WORD_DATA=y`（默认值，也是让云端能"听懂唤醒词"的关键），
所以**走的是上面那个分支，`popup.ogg` 根本不会被播放**。实测证据（两条独立验证）：

```bat
:: 1) 链接进来的音效里没有 popup
C:\Espressif\tools\xtensa-esp-elf\esp-13.2.0_20250707\xtensa-esp-elf\bin\xtensa-esp32s3-elf-nm.exe --defined-only build\xiaozhi.elf | findstr _ogg_start
::    → 19 个：0..9 activation err_pin err_reg exclamation low_battery success upgrade vibration wificonfig
::      （popup 与 welcome 都不在）
:: 2) popup.ogg 的字节不在 elf 里，success.ogg 的在
```

**所以：唤醒那一刻本地是静音的**，你听到的那句（"在呢""圣诞快乐"之类）是**云端 TTS**，
由 §4 的人设/开场白决定——这也是为什么"圣诞个性化语音"的主战场在云端。

> 想改成"唤醒就响本地音效"也能做：把 `CONFIG_SEND_WAKE_WORD_DATA` 设为 `n` 重新编译。
> **但不建议**：它会让服务器收不到唤醒词音频，改变现在已测通的对话流程。
> 我准备的 `popup.ogg`（雪橇铃 / 可选"圣诞快乐！"人声）已经就位，真想要时改这一个开关即可。

### 2.3 真正会响的本地音效 = 2 处

| 时机 | 音效 | 现状 |
|---|---|---|
| **开机联网就绪**（`protocol_->Start()` 成功后，`application.cc:545`） | `success.ogg` | ✅ **已换成《铃儿响叮当》，一烧录就能听到** |
| **进入配网模式**（`wifi_board.cc:54`） | `wificonfig.ogg` | 默认保持原厂中文提示；可选语音包里已备**圣诞风中文提示**（见 §5） |
| 尚未激活 | `activation.ogg` | 未改（要念验证码，保持清晰） |
| 出错 / OTA 升级 / 服务端 alert | `exclamation` / `upgrade` / `vibration` | 未改（提示性声音保持原样更清楚） |

---

## 3. 验收步骤（烧录 + 该听到什么）

**前置**：先按 §5 确认语音包（默认就是 chime，什么都不用做）。

1. 双击 `C:\AITOY\ESP-Spot测试菜单.bat` → 选 **7（圣诞个性化测试）**。
   它会先问你要哪套音效包（1=铃儿响叮当 / 2=圣诞人声 / 3=原厂 / 0=不改），再进烧录流程。
   （选 **6** 是同一套固件、不带音效包选择，日常对话测试用 6 也行。）
   板子若在深睡，脚本会提示"敲板子/按 KEY/拔插电池"，它会自动等串口再烧录。
2. 烧录完成后串口日志正常滚动（唤醒词/联网相关），**文案的圣诞化主要体现在 `Alert` 行**，
   例如配网时：
   ```
   W (...) Application: Alert [gear] 配网模式: 手机连接热点 Xiaozhi-xxxx，浏览器访问 192.168.4.1
   ```
   若出现任何失败，注意状态词已变成"**糟糕**"（原"错误"）：
   ```
   W (...) Application: Alert [circle_xmark] 糟糕: 发送失败，请检查网络
   ```
   > 注意：`圣诞老人正在准备礼物...` 这类文字**在本板上不会打印**（原因见 §2.1），
   > 不要以它作为验收标志。
3. **配网阶段**：如果你的板子还没连过 Wi-Fi，会进入配网模式并播 `wificonfig.ogg`
   （原厂中文提示；若已换成 santa 包，则听到圣诞风提示："要联网啦，请用手机连上圣诞热点…"）
   串口期待：`WifiConfigurationAp: Access Point started with SSID Xiaozhi-xxxx`
4. 配网成功、连上服务器后 → **🔔 应当听到《铃儿响叮当》的钟琴声**（约 2 秒）。
   串口期待：`Websocket: Connecting to websocket server: ... with version: N` → `Session ID: ...`
   → `Application: STATE: ...`（进入待命）。**铃声就是这一步的验收标志。**
   说"你好小智" → 唤醒后**本地无声，直接听云端回复**（见 §2.2）。

**没听到铃声的常见原因**：
- 没连上服务器（`protocol_started` 为假就**不会**播放）→ 先确认 Wi-Fi 和平台账号；
- 音量/静音状态、喇叭线松（交接文档 §9）；
- 烧录没带上新固件 → 看 `build\xiaozhi.bin` 时间戳。

---

## 4. 云端配置（交接文档 §8 A2）——**这才是"圣诞个性化语音"的关键**

> 📋 **一步一步的操作手册见 `christmas-assets\小智控制台配置步骤.md`**
> （含"验证码只能听"的绑定说明、每一项该填什么、6 句验收话术、要我代做需要什么）。
> 一句话版：登录 **https://xiaozhi.me** → 绑设备 → 编辑智能体 → **角色介绍**里粘贴下面这段 → 选音色 → 保存重启。

控制台里要配四项，内容我全写好了：

| 项目 | 用什么 | 文件 |
|---|---|---|
| **人设 + 知识（合一版，直接整段粘贴）** | **1692 字，含家庭信息占位、来历/习俗/歌曲/故事/礼物/游戏/边界** | `christmas-assets\圣诞人设+知识_合一版(直接粘贴).txt` |
| 人设/提示词（长版，平台字数宽裕时用） | 正式版 或 精简版 | `christmas-assets\圣诞老人人设提示词.md` |
| **知识库** | 控制台有"知识库/MCP"入口才上传；没有就用上面的合一版 | `christmas-assets\圣诞知识库.md` |
| **音色** | 选"童声 / 温暖男声 / 活泼女声"（**最影响听感的一项**） | 平台音色列表 |
| 开场白 | 例："圣诞快乐！我在这儿呢，想聊点什么？" | 平台设置项 |

**配置顺序建议**：先绑设备 → 再配人设 → 再传知识库 → 最后选音色 → 用 §4 末尾的 6 句话术验证。

**知识库里最该先改的**：`圣诞知识库.md` 的"**一、我们的家**"一节是占位内容
（孩子名字/年龄/喜好、家人的称呼与喜好、家里的规矩），改成真实信息后，
"它真的认识我"的效果会立刻出来（验证话术第 4 条就是测这个）。

> 平台界面细节我无法远程确认。哪一步找不到入口，把控制台截图发我，我按图指出点哪里。

---

## 5. 语音包切换（chime / santa / stock）

三种包，**一条命令切换**（切换后需重新编译烧录，音频是以文件形式编进固件的）：

```bat
cd C:\AITOY\christmas-assets
apply-voice.bat chime     :: 默认：雪橇铃唤醒音 + 开机《铃儿响叮当》，配网提示保持原厂
apply-voice.bat santa     :: 可选：三处都用中文圣诞人声（含配网提示）
apply-voice.bat stock     :: 全部还原成原厂音效
```

然后重建（**增量重建，不动 sdkconfig**）：

```bat
C:\AITOY\rebuild-idf55.bat C:\AITOY\esp-spot\example\xiaozhi_wakeword_up
```

或用测试菜单 6 直接烧录（它会 `build` + `flash`）。

**santa 包的三句话**（Windows 中文语音 Microsoft Huihui 合成，已自动裁掉首尾静音）：

| 文件 | 内容 | 时长 |
|---|---|---|
| `popup.ogg` | "圣诞快乐！" | 0.92s |
| `success.ogg` | "圣诞快乐！小精灵准备好啦。" | 3.7s |
| `wificonfig.ogg` | "要联网啦，请用手机连上圣诞热点，再打开浏览器设置页面。" | 6.7s |

> 这是**离线合成音色**，比原厂录音偏"电子味"，所以默认不开、由你决定。
> 真正好听的"圣诞嗓音"建议在云端音色里选（§4）。

---

## 6. 唤醒词：保持"你好小智"（不要改）

- 现状 `CONFIG_SR_WN_WN9_NIHAOXIAOZHI_TTS=y`，即"你好小智"。
- **改唤醒词需要另外的 SR 模型**：esp-sr 内置的唤醒词就那几个（你好小智/你好小鑫/嗨乐鑫/你好喵伴…），
  里面没有圣诞相关词；换成自定义唤醒词（Multinet 方案）需要额外模型且误唤醒率更高。
- 更要紧的是：**"你好小智"是与小智云平台绑定的标准唤醒词**，官方 App 也按它识别设备。
  改成别的可能影响配网/App 识别。
- 所以结论：**保持不动**。若你确实想换，告诉我目标词，我先查有没有可用模型再动。

---

## 7. 我**没有**做的三件事（附原因）

| 想法 | 为什么没做 |
|---|---|
| 把配网热点名 `Xiaozhi-xxxx` 改成 `Santa-xxxx` | 小智 App 靠 `Xiaozhi` 前缀自动发现设备，改名可能让 App 认不出；且交接文档/测试预期也写的是它 |
| 改配网网页（`managed_components\78__esp-wifi-connect\assets\*.html`）成圣诞风 | 在 `managed_components` 里，组件管理器重新解析依赖时会被覆盖，改动不可靠 |
| 把 **16 颗板载灯环（IO45）** 接到小智固件上做圣诞灯效 | 现在是 `CircularStrip led(LED_GPIO=IO11, 1)`（单颗状态灯）。改 `GetLed()` 指向 IO45/16 颗是可行的（`rotate_ctrl` 已验证 IO45 可用），但会动到已测通的灯效路径，且玩偶内部可能遮住灯环。**想做我可以单独做一版并实测** |

---

## 8. 装进玩偶（交接文档 §9）落地清单

按顺序做，装完必须回归测试：

1. **断电再接线**（带电插拔喇叭/灯环可能烧功放）。
2. **触摸飞线**：IO3 / IO9 / IO13 / IO14 各引一根到玩偶不同部位（鼻子/帽子/耳朵/肚子）。
   线尽量短（<5cm）、分开走、远离电源线与电池；**别用金属箔屏蔽**。
   手上接触面积越大越灵敏，玩偶填充物会削弱灵敏度 → **装好后把阈值再往下调**
   （`LIGHT_TOUCH_THRESHOLD` 0.06 → 0.04/0.03，见交接文档 §5.6）。
3. **音频**：喇叭开口别被填充物堵住；**麦克风孔必须露出来**（否则唤醒词识别不到）。
   注意 **IO6 必须拉高**才会给 codec 供电（板级代码已处理，但改电源控制时要留意）。
4. **灯环**：数据脚 IO45；装进去若被遮挡，可把灯环挪到眼睛/胸口。
5. **电池**：固定牢，别拉扯焊盘；长期不用断开电池。
6. **板子固定**：手势/摇晃检测依赖刚性，固定后再跑一次 `bmi220_demo` 自检确认阈值仍适用。
7. **深睡**：静置 10 分钟进深睡（`kDeepSleepTimeoutSeconds = 10*60`），抱起/移动会唤醒。
8. **回归测试**：用 `ESP-Spot测试菜单.bat` 依次跑 1~6，确认没退化。

---

## 9. `C:\AITOY\christmas-assets\` 文件清单

| 文件 | 作用 |
|---|---|
| **`小智控制台配置步骤.md`** | **云端配置的操作手册**：绑设备（验证码只能"听"）、每个字段填什么、验收话术、常见坑、要我代做需要什么 |
| **`圣诞人设+知识_合一版(直接粘贴).txt`** | **最常用**：1692 字的成品，整段粘进控制台"角色介绍"就能用（含知识库精华） |
| `圣诞老人人设提示词.md` | 人设提示词（正式版约 700 字 + 精简版 + 6 句验证话术），字数宽裕时用 |
| `圣诞知识库.md` | 完整知识库（来历/各国习俗/圣诞歌/故事骨架/礼物/手工游戏/边界安全 + "我们的家"待填一节），平台有知识库入口时上传 |
| `make_christmas_sounds.py` | 音效合成器（纯标准库，无 numpy）：输出 `wav\popup.wav`、`wav\success.wav` |
| `make-ogg.bat` | `wav\*.wav` → `ogg\*.ogg`（与仓库 `scripts/mp3_to_ogg.sh` 同规格）；顺带把 `wav\*_santa.wav` 转成 `optional-voice\*.ogg`（带首尾静音裁剪） |
| `tts_santa.ps1` | 用 Windows 中文语音（Microsoft Huihui）离线合成圣诞语音；中文文本放在 `text\*.txt` |
| `text\*.txt` | 三句圣诞语音的文本（UTF-8 带 BOM） |
| `verify_christmas_sounds.py` | **旋律校验**：用 Goertzel 测每个音窗的主频，确认音高/旋律正确（不靠耳朵） |
| `check_ogg_structure.py` | **格式校验**：按固件 `PlaySound()` 的解析规则检查 OggS 分页/OpusHead/OpusTags/帧长 |
| `apply-voice.bat` | `chime`/`santa`/`stock` 一键切换工程里的语音包（切换后必须重新编译烧录） |
| `ogg\` | 圣诞音效（当前默认包） |
| `optional-voice\` | 可选中文圣诞语音包 |
| `original\` | **原厂音效备份**（popup/success/wificonfig） |
| `wav\` | 合成中间产物（可删） |
| `build.log` | 本次 IDF 5.5 构建日志 |

**测试菜单相关**（在 `C:\AITOY\`）：
| 文件 | 作用 |
|---|---|
| `ESP-Spot测试菜单.bat` | 已加**第 7 项：圣诞个性化测试** |
| `run-christmas.bat` | 第 7 项的实现：问你要哪套音效包 → `apply-voice.bat` 切换 → 等待串口 → 烧录 → 监视（**不在自己窗口里激活环境**，环境激活交给 `run-test.bat`，避免同一会话二次 `export.bat` 破坏环境） |

**重新生成音效**（改了配方后）：
```bat
cd C:\AITOY\christmas-assets
python make_christmas_sounds.py      :: -> wav\popup.wav / wav\success.wav
make-ogg.bat                         :: -> ogg\*.ogg（+ optional-voice\*.ogg）
python verify_christmas_sounds.py wav\popup.wav wav\success.wav   :: 旋律自检
python check_ogg_structure.py ogg\popup.ogg ogg\success.ogg       :: 格式自检
apply-voice.bat chime                :: 装进工程
```

---

## 10. 本次改动为什么"听起来"是这样的（技术备注）

- 音效格式严格对齐原厂：**Opus-in-OGG，16kbps、单声道、OpusHead 声明 16000Hz、60ms 帧**
  （与仓库 `scripts/mp3_to_ogg.sh` 完全一致）。这一点必须严格：
  固件会**按文件里声明的采样率重建 Opus 解码器**（`audio_service.cc:SetDecodeSampleRate`），
  用非标采样率会在唤醒路径上多引一条重采样分支。
- 响度对齐原厂（用 RMS 对齐，不是简单压峰值）：新 popup 与原版 popup 都在 **≈ -18 dBFS** 一档，
  避免"唤醒音比原厂响一截"的突兀感。
- 旋律用**公有领域**的《铃儿响叮当》(1857) 动机（E E E | E E E | E G C D E），
  音色是自写的钟琴/八音盒合成（基频 + 4 个分音 + 指数衰减），**没有使用任何受版权保护的录音或歌词**。
