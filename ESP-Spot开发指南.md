# ESP-Spot 玩偶操作指南（中/英/西三语 · 两条线路均已验证通过）

> 板子：ESP-Spot V1.3（ESP32-S3，串口**自动识别**：`tools\find-com-port.ps1`，2026-09-28 实测 COM7）｜IMU 实为 **BMI220**（文档写 BMI270）
> 状态：**唤醒词 / 5 个触摸点（4 语音 + 1 音乐）/ 云端对话 在中/英/西 全部通过** ✅（摇晃·灯效尚未接入生产固件，见 §七）
> **交接（先读这份）**：**`ESP-Spot玩偶_交接文档_20260926.md`**（合并版 **v3**：全配置 + 密钥 + 危险操作 + 坑清单 + **§4 2026-09-28 扩产（30 SKU/45 角色/135 套）** + 下一步任务 §8）
> **下一步**：①**135 套逐套真机验收**（菜单第 4 项 / `doll-test-21.ps1`，本轮真机验的是播放行为与抽测套）②**上云**：`ESP-Spot玩偶_云端迁移执行方案.md`（交接 v3 §8.4）③摇晃/灯效、深睡 bug（见 §七）
> （**新增 8 角色 + 扩产到 45 角色 / 135 套已于 2026-09-28 完成**，见交接 v3 §4；`下一步任务_新增8角色_提示词.md` 与 `新角色设计稿_20260927.md` 已是历史过程稿）
> **规模方案**：`ESP-Spot玩偶_服务器规模方案.md`（2000/1万/10万/50万/更大）
> 验收判据：`135套验收清单.md`（自动生成，含 BGM；**原 `21套验收清单.md` 已改名**）｜ 语音与人设生产线：`doll-voice\README.md` ｜ 智控台机制：`ESP-Spot玩偶_自建侧完整版说明.md`
> **现役 TTS = 火山（豆包）2.0**（本地语音包与云端对话同一把嗓子）；预算口径见 `doll-product\技术选型与成本对比_内部.md`

---

## 一、最短路径：用测试菜单

**双击 `C:\AITOY\ESP-Spot测试菜单.bat`**，输入数字回车（**2026-09-26 深夜改版：22 项 → 14 项**）：

```
--- 体验 / 验收（最常用）---
 1. 一键准备 + 全套体验  推荐（选角色+语言 → 刷固件/资源包/绑定 → 打印体验卡）
 2. 火山线路体检          3. 云端音色一致性验证（135 套自动报表）
 4. 135 套交付验收
--- 音频素材 ---
 5. 只烧一套资源包        6. 音色试听（火山候选，默认三轮 21+30+9 = 60 槽）
 7. 音乐试听（BGM）       9. 重建 135 个资源包（含 BGM）
10. 重建 135 套语音音频    11. 生成交付音频包（45 角色 × 3 语 + zip）
--- 服务器 / 音色矩阵 ---
 8. 启动自建服务器（Docker + 4 容器 + 健康检查）
12. 音色矩阵：预览 / 同步      （改完 voices.json 后用）
--- 体检 / 串口 ---
13. 端口体检 · 串口监视器（3=秒开监视器 4=带复位 5=idf monitor 6=释放串口）
14. 触摸读数（读原始电容值，标定阈值用）
```

**常态测试就用 1（一键准备 + 全套体验）→ 按体验卡 ①唤醒 ②四个触摸点 ③音乐点（IO7）④云端对话 走一遍**。
改完音色/音乐后：9（重建资源包）→ 1（准备一组）；改完 voices.json 后：10（重建语音音频）→ 12（矩阵同步）→ 9 → 1；交付前：11（生成交付包）。
第 5 项（只烧资源包）是最省时的一条路：不重编固件，约 1 分钟就能换一套角色语音。
**菜单里的角色清单是动态的**（第 1/2/5 项都调 `tools\list-roles.ps1` 读 `doll-voice\voices.json`）→ 以后加角色**不用改 .bat**，清单自动跟着长。
**角色已编号化（2026-09-28）**：编号 = 组字母-产品号-变体号（`a` = 圣诞组、`b` = 万圣组），例 `a-1-1` = santa、`a-1-2` = santa_r05、`b-3-2` = skeleton_r24；**输入框里输编号或 slug 都认**。要看全部编号：`powershell -File C:\AITOY\tools\list-roles.ps1 -Numbered`（45 角色 = 基础 15 + SKU 30）。
（旧编号全部作废：旧 14→新 8、旧 6→新 1、旧 11→新 3、旧 10→新 4、旧 21→新 2；旧菜单备份在 `_archive\ESP-Spot测试菜单_20260926_备份.bat`。
旧的硬件演示项——深睡/手势/触摸/音频/灯环——已从菜单下线，那些演示工程仍在 `esp-spot\example\` 下，需要时用 `build-idf55.bat` 单独编。）

流程：**菜单开新窗口 → 激活环境（约 10 秒）→ 等待串口**（板子在深睡就敲一下/按 KEY/拔插电池）**→ 自动烧录 → 自动监视**。
退出监视器按 **Ctrl+]**；测试窗口关闭后回菜单选下一项。

> 是否自动睡眠由固件 Kconfig 的 `ESP_SPOT_DEEP_SLEEP_TIMEOUT` 决定（测试用的 console 变体设 0 = 永不睡），
> 跟菜单项无关；板子真在深睡时：按 KEY / 敲板子 / 拔插电池唤醒，或用 `check-com-port.ps1` 体检。

---

## 二、每个测试的预期现象

| 菜单 | 操作 | 成功标志 |
|---|---|---|
| **1 一键准备 + 全套体验** | 输角色（**编号或 slug 都行**）+ 语言（1=自建 2=小智官方 3=只出试听） | ①刷固件+资源包+切绑定全程 `[OK]` ②打印"体验卡"：①唤醒 ②四个触摸点 ③音乐点 ④云端对话 + 六项判据 ③**固件预检**会 grep 二进制里有没有 `bgm=IO`（没有就停下报错） |
| **2 火山线路体检** | 单套跑一轮 | 引擎=`TTS_HuoshanApiKey` / 音色==本地包音色 / 后期=`同源后期已装配` / 打印首字延迟（中文正常 700~900 ms） |
| **3 音色一致性验证** | 135 套自动跑（**分批跑**，单批约 10 分钟） | 报表 `christmas-assets\cloud-sweep-<日期>.csv` 该批 **全 PASS**（本轮 90 槽批次 = 90/90），「后期处理」列不是"无配方" |
| **4 135 套交付验收** | 逐套烧包+抓日志（**135 套，约 30 分钟/批**） | 每套 `voice pack: 16/16 clips present` + `Command: <唤醒词> ... Action: wake` + `OTA server in use:` 与线路一致；**退出时默认不刷回生产固件**（回车=不刷回，要刷回输 `Y`） |
| **5 只烧一套资源包** | 选角色+语言 | `[OK] 资源包已写入`，约 1 分钟（不重编固件，最快换角色法） |
| **6 音色试听** | 生成**三轮 60 槽**试听包（21 + 30 + 9） | 打开 `音色试听4_火山\`→`音色试听6_火山\`：每槽位一条 mp3，候选依次连播（间隔 0.7 s），共约 294 条候选 |
| **7 音乐试听** | 打开 BGM 候选 | 打开 `BGM素材\`（30 秒截取版 + `素材清单.csv` + 来源与许可） |
| **9 重建 135 个资源包** | 改过台词/唤醒词/音乐后 | 135 个 `packs\*-assets.bin`，每个 < 8 MB（实测 2.94~3.17 MB）；`show-pack.py` 审计应见 **`files: 21  clips: 19`**（16 语音 + 3 BGM） |
| **10 重建语音音频** | 改过 voices.json 后（135 套，分批跑） | 跑完**必须** `verify-packs.ps1` → **clips checked: 2160** + 结构 2160/2160；只补新部位用 `-OnlyKeys hand_1,hand_2`（老音频零重渲染） |
| **11 生成交付音频包** | 交付前（**最后一步**） | `交付素材_方案一_{中,英,西}音频\` 各 **855 段**（45 角色 × 19）+ `音频清单.csv` + `README.md` + zip（各 ~60 MB） |
| **13 端口体检/串口监视器** | 3=秒开监视器 4=+复位 6=释放串口 | 能看到 `voice pack: 16/16 clips present`、`CustomWakeWord: Command: ...`、`touch pads ready: ... bgm=IO7` |
| **14 触摸读数** | 逐个摸 5 个焊盘 | 对应通道电容值明显变化（标定阈值用；**接新触摸点后必做**） |

### 真机"摸一遍"的完整样子（第 1 项体验卡的判据）

① 说唤醒词 → 本地应声（`wake.ogg`）+ 进入聆听
② 摸 4 个语音点（IO3 鼻子 / IO9 帽子 / IO13 肚子 / IO14 脖子）→ **各自立刻**出声；连续摸不同点，永远只有一条在响；鼻子长按 `nose_long`
③ 摸**音乐点 IO7** → **立刻**出音乐（不是等 1~2 秒），3 首里随机、不连播同一首、**这一点不播台词**；**摸完立刻再摸一次 → 新的一首立刻接上、前一首被截断、不叠**
④ 对娃娃说话 → 用**火山音色**（与本地同一把嗓子）按人设回答（服务器日志 `[aitoy] 同源后期已装配 ...`）；**它正在说话时摸任意触点 → 触摸礼让（说话被中止，改播触摸音频），不叠**

> **方案 B（2026-09-28，交接 v3 §4.4）**：本地音频播放期间**不上行**（串口成对日志 `local clip playing -> upstream muted` / `local clip finished -> upstream resumed`）→ 本地台词不会再被云端 ASR 听见，**"玩偶自己应答自己 / 唤醒语被云端打断"已解决**。
> 这四条"播放行为"（**立刻出声 / 立刻打断 / 不重叠 / 礼让对话**）是**固件级**的，写在共享固件里，所以**所有角色自动生效**（含以后新增的角色）；
> 坏了的三种典型日志：没 `bgm=IO7` 而是 `bgm pad DISABLED by config` = 该点被编译期删掉；`touch: bgm pad` 和 `play` 隔很久 = 又变回阻塞式播放；两条 `play` 同一毫秒 = 取消机制失效。
> 没有屏幕：所有文案只进串口日志，别以"屏幕显示"为判据。

---

## 二·补、启动自建服务器（第 8 项，动任何云端测试前先做）

```bat
:: 1) 启动 Docker Desktop（已装好，但默认不自启）
:: 2) 启动服务器（4 容器：语音服务 + 智控台 8002 + MySQL + Redis）
cd C:\AITOY\xiaozhi-server
docker compose -f docker-compose.full.yml up -d
docker logs -f xiaozhi-esp32-server        :: 看日志（Ctrl+C 退出查看，不影响容器）
docker compose -f docker-compose.full.yml ps   :: 4 个 Up 才对

:: 3) 自测 OTA 接口（应打印下发给设备的 ws 地址）
curl http://192.168.0.104:8002/xiaozhi/ota/
```

改过 `patches\` 里的补丁后要 **`docker restart xiaozhi-esp32-server`**（`up -d` 不会重启已在跑的容器，Python 模块已在内存里）。
改了智控台的模型/音色行 → 清 Redis 缓存（见 §四）。

---

## 三、手动构建（需要时）

| 工程 | 命令 |
|---|---|
| IDF 6.1 工程（手势/灯带/深睡） | 双击 `esp-idf-cmd.bat` → `cd 工程` → `idf.py -p <口> flash` → `idf.py -p <口> monitor`（`<口>` 先跑 `powershell -File C:\AITOY\tools\find-com-port.ps1` 现认；或直接用 `flash-idf55.bat <工程>` / `monitor-idf55.bat <工程>`，不写口就自动认） |
| IDF 5.5 工程（音频/小智/触摸） | `build-idf55.bat <工程路径>` 然后 `idf.py -p <口> flash`（口同上） |
| ADF 例程 | `build-adf-example.bat <工程路径>`（自动设 `ADF_PATH`）—— ⚠️ **`esp-adf` 框架 2026-10-05 已删**（省 1.17 GB）：要做 ADF 例程先 `git clone` esp-adf 到 `C:\AITOY\esp-adf` 再跑 `install-vendored.bat` |
| **增量重建（不动 sdkconfig）** | `rebuild-idf55.bat <工程路径>` |
| **烧录/监视（自动清残留监视器）** | `flash-idf55.bat <工程> [COM口]` / `monitor-idf55.bat <工程> [COM口]`；**秒开监视器用 `tools\serial-monitor.ps1`（不需工程目录，`-Reset` 可看开机日志）** |
| **自建线路变体（智控台 8002）** | `build-console.bat cn flash` / `build-console.bat en flash`（**烧完必再烧资源包**） |
| **英文唤醒固件变体（en/es 语音包必须用它）** | `C:\AITOY\build-lang-en.bat`（编译）/ `build-lang-en.bat flash`（编译+烧录）；原因见下 |
| 生成触摸语音包（**135 套：45 角色 × 中/英/西**） | `powershell -File C:\AITOY\doll-voice\make-pack-tts.ps1 -Role bear -Lang zh`<br>**只补新部位**：`-OnlyKeys hand_1,hand_2`（volc TTS 不可字节复现，老音频一条都不重渲染）<br>批量：`regen-all-volc.ps1`（可 `-Only santa-zh`）｜质检：`verify-packs.ps1`（要 2160/2160）｜出资源包：`build-all-packs.ps1`｜对账：`tools\check-consistency.ps1`（详见 `doll-voice\README.md`） |
| **BGM 转档 / 取曲** | `doll-voice\make-bgm.ps1`（16k/24k/−22 LUFS）｜`fetch-bgm.ps1`（Pixabay 直链下载+截取） |

**板子在深睡、串口不存在时**：双击 `flash-when-ready.bat` → 等"环境已就绪" → 拔插电池 → 自动烧录。

---

## 四、当前各工程状态

> ⚠️ **唤醒词是"按语言分固件"的**（esp-sr 编译期限制，2026-09-23 实测）：`esp_mn_speech_commands.c` 里
> 英文命令词走 `flite_g2p()` 音素化、中文走拼音直连，二者由 `CONFIG_SR_MN_EN_MULTINET7_QUANT` 二选一编译。
> **铁律：语音包语言必须与固件唤醒语言一致**。刷错的表现：唤醒词注册成功但**永不触发**，
> 日志有 `invalid command, please check format, <唤醒词>`（`doll-test-21` 会自动认出来并提示刷哪版）。

### 4 个固件变体（选对了才连得上、才叫得醒）

| 固件 | 唤醒词 | 娃娃连到 | 烧录命令 |
|---|---|---|---|
| `build/` | 中文 | 小智官方 | `flash-idf55.bat C:\AITOY\esp-spot\example\xiaozhi_wakeword_up` |
| `build-en/` | 英文 | 小智官方 | `build-lang-en.bat flash` |
| `build-console/` | 中文 | **自建智控台 8002** | `build-console.bat cn flash` |
| `build-console-en/` | 英文 | **自建智控台 8002** | `build-console.bat en flash` |

### 产品档固件（"一款产品一块板"，2026-10-05 起第 1 项会自动选它）

同一块板的四个触摸引脚（IO3/IO9/IO13/IO14）装进不同产品时答的台词不同 —— 真源是
`tools\touch-profiles.txt`（每行一款产品：四触点功能 + 灵敏度档 + bgm/filter/led/sleep）。
编/烧都用 `build-test-profile.bat <产品tag> [flash [COMx]]` → 产物在 `build-<产品tag>\`。
**菜单第 1 项现在会自己判断**：选到有产品档的角色（如 `skeleton_r31`）就刷对应的产品档固件，并**实测开机日志里的
`touch pads ready (profile): …` 与产品档逐字比对**（对不上就重刷）；体验卡也按产品档报四个触点。
⚠️ **产品档固件是中文唤醒的**（esp-sr 一个固件只认一种唤醒语言）→ **英文/西语套走通用 `build-console-en`，
四触点 = 生产映射**；要按产品档验四触点请用**中文套**。

**一键准备一组**（自动选对固件+烧资源包+切绑定，并打印验收卡）：
```powershell
:: 菜单里就是第 1 项；命令行等价于：
cd C:\AITOY\tools\loadtest
powershell -File prep-group.ps1 -Role skeleton_r31 -Lang zh -Line console   :: 自建侧（产品档会自动上）
powershell -File prep-group.ps1 -Role santa -Lang en -Line official         :: 小智侧
```

> 🧹 **2026-10-05 目录清理**：**所有 `build-*` 目录与 `doll-voice\packs` 都已删**（`C:\AITOY` 13.08 GB → 8.39 GB，
> 剩下的 5.5 GB 是 app 线的 `app\` + `_tmp\flutter_setup`）。**要烧任何一档固件/任何一套资源包，先按上面的命令重建**
> （固件 10~15 分钟/档、资源包约 10 秒/套）；第 1/5 项缺资源包时会明确提示先生成，不会静默出错。
> 另：`esp-adf` 已删（要 ADF 例程先 clone + `install-vendored.bat`）；选音色的记录搬到了 `doll-voice\_选音色记录\`。

### 自建侧（智控台）操作要点

```powershell
docker desktop start                                   :: Docker 默认不自启
cd C:\AITOY\xiaozhi-server; docker compose -f docker-compose.full.yml up -d
:: 换角色 = 改一行绑定（不用重启娃娃，下次连接生效）
docker exec xiaozhi-esp32-server-db mysql -uroot -pxiaozhi_db_pw -e "USE xiaozhi_esp32_server; UPDATE ai_device SET agent_id='ag_santa_zh' WHERE mac_address='d0:cf:13:31:64:4c';"
:: 改了智控台的模型/音色行 → 清缓存（否则接口返回旧值）
docker exec xiaozhi-esp32-server-redis redis-cli -a xiaozhi_redis_pw --no-auth-warning DEL server:config sys:params model:data:* timbre:details:*
:: 西语 ASR 四选一（百炼 / 离线 Vosk / Groq / 豆包）
powershell -File C:\AITOY\tools\loadtest\set-es-asr.ps1 -Provider qwen -ApiKey sk-xxx
```

| 功能 | 工程 | IDF | 状态 |
|---|---|---|---|
| 手势演示 | `C:\AITOY\bmi220_demo` | 6.1 | ✅ 实测通过 |
| 深睡唤醒 | `esp-spot\example\any_wake_deepsleep` | 6.1 | ✅ 实测通过（敲击唤醒） |
| 触摸 | `esp-spot\example\simple_touch` | 5.5 | ✅ 实测通过（阈值 0.06） |
| 音频 | `esp-spot\example\adf\touch_play_mp3` | 5.5 | ✅ 实测通过（FreeRTOS 补丁 + 音频分区） |
| 灯环（单板） | `...\gesture_ctrl_led_strip\rotate_ctrl` | 6.1 | ✅ 实测通过（IO45/16 颗） |
| **小智 AI 对话（线路 A）** | `esp-spot\example\xiaozhi_wakeword_up`（`build/` + `sdkconfig`） | 5.5 | ✅ **实测通过**（人设「圣诞老人·中文」+ 音色「幽默大爷」） |
| **自建 AI 对话（线路 B）** | 同上工程（**`build-console/` / `build-console-en/`** + `sdkconfig.console(.en)`） | 5.5 | ✅ **实测通过**（火山 TTS / 语音包同源 + DeepSeek；服务器 `C:\AITOY\xiaozhi-server` 4 容器） |
| 灯带（双板） | `tap_ctrl` / `led_strip_receiver` | 6.1 | ✅ 编译通过，未双板联调 |

---

## 五、引脚速查（详见交接文档 §1）

- **灯环**：IO45（`rotate_ctrl` 演示 16 颗 WS2812）—— **2026-10-03 起生产固件可接灯环**：产品档表第 12 列 `led=<GPIO>x<颗数>`（santa 板 = `45x12`，IO45 上 12 颗外接环）→ Kconfig `ESP_SPOT_LED_GPIO/COUNT` → `GetLed()` 驱动它，灯效用现成状态机；缺省仍是 IO11 单颗状态灯｜**触摸**：IO3 鼻子 / IO9 帽子 / IO13 肚子 / IO14 脖子 / **IO7 = BGM 音乐点（第 5 个，2026-09-26 新接）**
- **触摸通道限制**：ESP32-S3 触摸通道**只在 GPIO0~GPIO14**；本板空闲且支持触摸的只有 **IO7 / IO8**（触摸通道号 = GPIO 号）
- **IMU 中断** IO5｜**I2C** SCL=1 SDA=2｜**I2S** WS=17 BCLK=16 DIN=15 DOUT=18
- **功放 PA** IO40｜**codec 电源** IO6（拉高使能）｜**MCU 电源** IO4
- **KEY** IO12（上拉，按下变高）｜**BOOT** IO0（下拉，按下变低）｜**状态灯** IO11｜**电池 ADC** IO10
- **外接灯带（接收端）** IO8｜右侧排针另有 IO19/IO20/IO7/IO42
- 深睡唤醒源：**只有 KEY（IO12）或 IMU（敲/摇板子）**；摸它、按 BOOT 都叫不醒

---

## 六、遇到问题先看这几条

| 现象 | 原因/处理 |
|---|---|
| 串口列表里没有任何 COM 口 | 板子在深睡（USB 断电）→ 敲板子/按 KEY/**拔插电池**；用 `check-com-port.ps1` 确认 |
| **串口在、但烧录每次都是 "Write timeout" 且娃娃完全没反应** | 芯片活着但卡死了（不是深睡——深睡会让 COM 口消失）。按顺序：① 关掉所有监视窗口 ② **拔 USB + 拔插电池，等 10 秒只插 USB** ③ 还不行就**按住 BOOT（上方键）插 USB** 进 ROM 下载模式，再用 `esptool --before no_reset flash_id` 探测。**已在两个 console 变体里关掉深睡**（见下），所以正常测试不会再进这个坑 |
| 娃娃动不动就"睡过去"、测试被打断 | console 变体已设 `CONFIG_ESP_SPOT_DEEP_SLEEP_TIMEOUT=0`（永不深睡，测试用）。要还原产品行为就在 `sdkconfig.console` / `sdkconfig.console-en` 里删掉这行或改成 `600`，重编即可 |
| `port is busy` / 烧录报 `run_serial_tool failed` | 上一个监视器没占着串口（**关窗 ≠ 进程退出**）。跑 `tools\free-serial-port.ps1`（菜单 13→6）释放；`flash-idf55.bat` 也会自动清 |
| 烧录报缺模块（rich_click/click） | 环境没激活好 → 用菜单（独立新窗口），别在同一窗口连跑多项 |
| 自建线路烧完连不上 | ①服务器起了吗（`docker compose ps` 应 4 个 Up）②娃娃和电脑同一 Wi-Fi ③看开机日志 `OTA server in use:` 是不是自建地址（`:8002`）④服务器日志有没有 401。**本机 IP 变了也会这样**（`check-com-port.ps1` 会提示） |
| 唤醒后本地应声但**没有对话** | 服务器侧 ASR/TTS 鉴权问题（火山单 Key）；看 `docker logs` 里有没有 `401` / `is not allowed` |
| 对话音色与触摸语音**不是同一把嗓子** | 云端没装配同源后期 → `docker logs xiaozhi-esp32-server \| grep -a '\[aitoy\]'` 应有 `同源后期已装配 voice=...`；没有就是补丁/配方没挂上（`patches\voice_fx.json` 必须一起上传！） |
| 娃娃自己回话 / 唤醒语被云端打断 | **2026-09-28 起由固件方案 B 切断**：本地音频播放期间不上行（看串口有没有成对日志 `local clip playing -> upstream muted` / `finished -> upstream resumed`）。若又出现，先查这套固件是不是含方案 B（4 个变体都要重编），交接 v3 §4.4 |
| **启动日志 `voice pack: 10/16 clips present`** | 板上 assets 是 **build 里那份 10 条默认包**（烧固件时被写回的）→ **补烧资源包**：菜单第 5 项 / `flash-assets.bat <角色> <语言>`。我们的 16 条包必须是 **16/16**（交接 v3 §6） |
| **摸 IO7（音乐点）完全没反应** | 先在串口启动日志里找 `bgm=IO7`：**没有它 = 固件编译期就把该点删了**（新增 Kconfig 符号没落进 sdkconfig，未定义被当 0）→ 检查 4 个 sdkconfig 里都有 `CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL=7` 后重编。有 `bgm=IO7` 但摸没日志 → 接线/阈值 → 用菜单 14 读数标定 |
| **摸点什么都不响（或两条音频一起响）** | 播放器曾是"逐包阻塞 + 多任务并发入队"→ 已修（串行 `doll_play` 任务 + `CancelLocalAudio()`）。若复现，抓串口看是否有 `play ... (async)` 与另一条 play 在同一毫秒 |
| 音频没声音（ADF 例程） | 确认 IDF 5.5 的 FreeRTOS 补丁还在、MP3 数据烧入 `flash_tone`（0x100000） |
| 触摸不灵 | 阈值调低（`DOLL_TOUCH_THRESHOLD`，0.06 起）；装进玩偶后要重标 |
| **深睡时摸它没用** | 深睡时触摸**不是**唤醒源：只有**按 KEY（IO12）**或**敲/摇板子（IMU）**能叫醒它；BOOT 键在深睡时也无效 |
| 小智配网页打不开 | 用手机配网；或浏览器明确 `http://192.168.4.1` 并加代理例外 |
| 控制台改了人设没生效 | **必须重启娃娃**（控制台会提示"保存配置成功，请重启设备"） |
| 怀疑板子坏了 | 先读交接文档 **§6 危险操作 / §7 坑清单（+ §4.7 本轮 8 条新坑）**，九成是深睡或环境问题 |

---

## 七、下一步（用户当前目标）

0. ⭐ ~~**本轮：5 款新产品（r31–r35）全流程落地**~~ **✅ 2026-10-05 已完成**（人设/三语台词 → 三轮音色试听定稿 → TTS/打包/上云 → sweep 15/15 → 产品档 + 菜单第 1 项认产品档 + 五块固件 → D 盘交付包收口）。总规模 **50 角色 / 150 套**；全过程与新增坑见 **《ESP-Spot玩偶_交接进度_20261005.md》§2/§5**。
   **现在待做的只有两件**：① **5 款新产品逐套真机验收**（skeleton_r31·zh 已跑通，其余 4 款 + 各 en/es 待测；走菜单第 1 项，或第 4 项按 `135套验收清单.md` 第 136–150 行逐套烧包）；② 硬件到货后装 **灯圈（WS2812@IO45）** 与 **电池开关**（1.25mm 2P 带开关延长线）。
1. ~~**新增 8 个角色**~~ **✅ 2026-09-28 已完成**（`hat`/`snowman`/`rabbit`/`cookie`/`skeleton`/`tree`/`beard`/`elf` 8 个 + 30 个 SKU = **45 角色 × 3 语 = 135 套**，全部能在菜单第 1 项里测）：结果与经验见交接 v3 **§4**（含 8 条新坑 §4.7）。当时的过程稿 `下一步任务_新增8角色_提示词.md`、`新角色设计稿_20260927.md` 只作历史记录。
   ⚠️ 那份"给老角色找参考版本音乐"的 txt（Libera / jingle cats / Taylor Swift）**用户已说作废**，别按它改现有 BGM。
   **没做完的：150 套逐套真机验收**（摸下去立刻出声 / 新音频立刻打断旧的 / 两条不重叠 / 摸点不与对话叠 —— 四条是固件级的、新角色自动继承，但**必须逐套验**，判据见 §一二 的"真机摸一遍"与交接 v3 §3.4）。
2. **再加角色 / 加 SKU** → **交接文档 §8.3 有从 voices.json 到云端智能体到验收的全流程**；BGM 复用见 **§8.2**；**克隆 SKU 注意 edge 回滚腿的 rate 要避开基线角色的配方键**（交接 v3 §4.7 坑 2）。
3. **把自建栈迁移到云服务器** → **`ESP-Spot玩偶_云端迁移执行方案.md`**
   （1 台服务器起步；`deploy\` 已有导出/部署/备份/同步脚本，迁移后改配置是一条命令的事。等用户买服务器）
4. **摇晃 / 灯效接入生产固件**（固件开发项，与云端无关）：
   灯环（IO45）**2026-10-03 已接入**：产品档表第 12 列 `led=<GPIO>x<颗数>`（santa 板 = `45x12`）
   → Kconfig `ESP_SPOT_LED_GPIO/COUNT` → `GetLed()` 驱动 IO45 上的 12 颗外接环，灯效用现成状态机
   （待机渐暗 / 唤醒红 / 说话绿 / 联网闪）。**摇一摇唤醒也同天修好**：`MOTION_EVT_SHAKE` 以前被
   `OnMotionEvent` 的 `default` 丢掉（推/拉又带 58dps 陀螺门）→ 摇得再猛不醒；现在 SHAKE 与
   推/拉走同一条上行唤醒。手势仍只在 `bmi220_demo` 演示工程里实现过；后续做法：用 `motion_detect`
   的其它事件（TAP/PICKUP/ROLL）触发额外灯效与本地语音。
5. **深睡 / 开关机**：产品档表第 13 列 `sleep`（生成器写 `CONFIG_ESP_SPOT_DEEP_SLEEP_TIMEOUT`）。
   **2026-10-04 起四块板都写 `off`（不自动睡，开机后一直待命）**：起因是用户实测"2 分钟睡着很死、
   摇/敲唤不醒"，且深睡中摸它本来就没反应（易误判"触摸失灵"）。**省电改由物理开关断电**：
   电池正极串一个 SPST 开关（关 = 真断电；开 = 待命；细节见交接文档 §1 电源那一行）。
   深睡机制本身保留（写 <秒数> 即启用），但"深睡后摇/敲能否唤醒"在这批板子上**尚未验证通过**。
   历史坑：IMU 中断锁存（`int_latch = BMI2_INT_LATCH` 且从不清）→ 睡/醒循环。
6. **装进玩偶**做实物交互测试：触摸飞线 <5cm、喇叭/麦孔别堵、装后重标触摸与手势阈值，然后按 §一 的常态流程回归。

> 相关脚本：`prep-group.ps1`（一键准备+体验卡）、`sweep_variants.ps1`（云端一致性，可按 `-OnlyRoles` 挑）、`tools\check-consistency.ps1`（135 槽逐槽对账）、`apply-voice-matrix.ps1`（音色矩阵同步）、
> `tools\{serial-monitor,free-serial-port,ps1-bom-check}.ps1` 与 `tools\selfcheck.py`、`doll-voice\` 全套生产线、
> `deploy\{export-local,first-deploy,set-cloud-address,sync-to-cloud}.ps1` + `deploy\{backup,restore,update}.sh`。
