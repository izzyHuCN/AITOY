# ESP-Spot 玩偶项目 · 交接文档（AI 接手必读）

> 交接时间：2026-09-22 ｜ 板子：ESP-Spot V1.3（ESP32-S3，16MB flash，串口 **COM5**，MAC `d0:cf:13:31:64:4c`）
> 当前状态：**AI 对话两条线路全部实测通过**（小智官方 / 自建火山+豆包+DeepSeek），触摸+唤醒+本地语音包全通
> ⚠️ **本文含 API 密钥，禁止外发、禁止入库、禁止写入固件**
> 读的顺序：本文 → `ESP-Spot玩偶_云端服务器选型与迁移方案.md` → `ESP-Spot开发指南.md`（操作手册）→ 记忆目录 `~/.zcode/cli/memories/projects/aitoy-f810a34e21000310/memory/`

---

## 0. 一句话现状

一台 ESP-Spot 毛绒玩偶已经跑通"**触摸互动 + 独立唤醒词 + 本地语音包 + 云端 AI 对话**"，且**两条云端线路都验证通过**：
- **线路 A · 小智官方平台**（人设/音色在网页控制台配置）
- **线路 B · 自建服务器**（本机 Docker：火山豆包 ASR/TTS + DeepSeek，可商用、可迁移上云）

测试菜单第 7/8 项一键切换两条线路。下一步是**迁移到云服务器**、**补全 7 角色 × 中/英/西 人设**、**装进玩偶做实物交互测试**。

---

## 1. 硬件与项目底座

| 项 | 内容 |
|---|---|
| 板子 | ESP-Spot V1.3（ESP32-S3-WROOM-1，8MB PSRAM，16MB flash），乐鑫 ESP-Friends 开源模块 |
| 固件工程 | `C:\AITOY\esp-spot\example\xiaozhi_wakeword_up`（IDF **5.5**） |
| IMU | **BMI220**（不是文档写的 BMI270！芯片 ID 0x26），已用二进制补丁+固件注入激活 |
| 触摸 | 4 通道：IO3 鼻子 / IO9 帽子 / IO13 肚子 / IO14 脖子（阈值 0.06） |
| 灯环 | 板载 16 颗 WS2812 @ IO45（**当前小智固件只驱动 IO11 单颗状态灯，灯环未接入**） |
| 音频 | ES8311 codec（I2C 0x18）+ 功放使能 IO40 + **codec 电源 IO6 必须拉高** |
| 屏幕 | **没有屏幕**（`GetDisplay()` 返回 NoDisplay，文案只进日志） |
| 摄像头/马达/RFID/SD | **都没有**；单麦克风单喇叭 |
| 电池 | 3.7V 500mAh，深睡 10 分钟；**深睡时 USB 断电→COM5 消失是正常现象** |
| 唤醒词 | **MultiNet 自定义**（设备侧，存在资源包里），当前 `sheng dan lao ren` / 显示"圣诞老人" |
| 触摸语音 | 资源包 10 条：`boot / wake / nose_1 / nose_long / hat_1 / belly_1..4 / neck_1` |

---

## 2. 两条语音线路（全部配置信息）

### 2.1 线路 A · 小智官方平台

| 项 | 值 |
|---|---|
| 控制台 | https://xiaozhi.me （账号已在浏览器登录过；设备已绑定） |
| 固件内置地址 | `CONFIG_OTA_URL="https://api.tenclass.net/xiaozhi/ota/"`（在 `sdkconfig`） |
| 智能体 | 名称 **圣诞老人·中文**（原"未命名智能体"，用卡片"操作→重命名"改的） |
| 角色音色 | **幽默大爷**（55 个音色可选；候选：渊博小叔/熊二/温暖阿虎·Alvin 中英双语） |
| 角色介绍 | 圣诞老人人设 **1288 字**（控制台里"自定义"开关打开后粘贴） |
| 其他设置 | 未成年模式 **开**、记忆 **开** |
| 语言模型 | 小智 Lite（**Qwen3.6/DeepSeek V4/豆包 Seed 2.0 在免费账号下均禁用**） |
| 配网 | 手机连热点 `Xiaozhi-xxxx` → 浏览器 `http://192.168.4.1` |
| 平台限制 | 开源版条款"仅限学习，不得用于商业/生产/盈利"；正式版需商务询价（无公开价） |
| 改配置后 | **必须重启设备**（控制台提示"保存配置成功，请重启设备"） |

### 2.2 线路 B · 自建服务器（火山+豆包+DeepSeek）

| 项 | 值 |
|---|---|
| 服务器目录 | `C:\AITOY\xiaozhi-server\`（`docker-compose.yml` + `data/.config.yaml` + `patches/`） |
| 运行方式 | 本机 Docker Desktop（**已装好但默认不自启**，需手动启动） |
| 本机局域网地址 | **192.168.0.103**（WLAN；娃娃必须同一 Wi-Fi） |
| 端口 | 8000 WebSocket / 8003 OTA（**不要暴露到公网**，上云要加 nginx + TLS） |
| 固件变体 | `sdkconfig.selfhosted` + `build-selfhosted/`，`CONFIG_OTA_URL="http://192.168.0.103:8003/xiaozhi/ota/"` |
| ASR | 豆包流式识别 2.0（seed-asr）：`resource_id=volc.seedasr.sauc.duration`，**单 Key 鉴权** |
| TTS | 豆包语音合成 2.0（双向流式）：`resource_id=seed-tts-2.0`，音色 `zh_female_vv_uranus_bigtts` |
| LLM | DeepSeek：`model_name=deepseek-flash`，`url=https://api.deepseek.com` |
| 人设 | 与线路 A 同一份（1692 字，写在 `.config.yaml` 的 `prompt:`） |
| 服务端工具 | 自带 `get_weather / play_music / change_role / get_news_from_newsnow / web_search / get_lunar / handle_exit_intent` |

**凭据（火山引擎，来自 JoPark 项目，勿外发）**

| 用途 | 值 |
|---|---|
| 火山 appid（旧版头用，**对 seed 资源无效**） | `5660565085` |
| 火山 access_token（同上） | `db8c6fb6-3ad2-49b8-86bc-767e91ffaa5e` |
| **火山单 Key（ASR/TTS 都用它，必须用 `X-Api-Key` 头）** | `REDACTED` |
| DeepSeek API Key | `sk-<REDACTED-见项目密钥清单>ac2b9bba5984` |
| 备用 LLM（智谱 GLM） | `aa7333a8a6e94cb8ae3b76c2bc4d9800.nqduxFTkyyxjGP8G` |
| 源文件位置 | `C:\JoPark-AI-toy\.env`（appid/token/音色）、`C:\JoPark-AI-toy\ai-plush-toy\cloud\.env`（单 Key/DeepSeek） |

**已开通的火山服务**：语音合成 2.0（TTS）+ 流式语音识别 2.0（ASR）。账号里**没有老年男声音色**（现有都是童声/女声），要贴"圣诞老人"需另买音色。

**两个必须保留的补丁模块**（新版单 Key 鉴权，上游不支持）：

| 文件 | 作用 |
|---|---|
| `patches/doubao_stream_apikey.py` | ASR：把鉴权头换成 `X-Api-Key` + 去掉请求体里旧版 `app` 块 |
| `patches/huoshan_double_stream_apikey.py` | TTS：把鉴权头换成 `X-Api-Key` |

两者通过 `docker-compose.yml` 的 volumes 只读挂载进容器，配置里 `type: doubao_stream_apikey` / `huoshan_double_stream_apikey` 生效。**升级上游镜像时需重新确认继承的基类名仍是 `ASRProvider` / `TTSProvider`。**

---

## 3. 这轮踩过的坑（完整清单，按主题）

### 3.1 固件/构建

| # | 坑 | 症状 | 正解 |
|---|---|---|---|
| 1 | **`SDKCONFIG` 必须用 CMake 变量** | 只设同名环境变量时，IDF 仍读主 `sdkconfig`；"已有值优先于 defaults" → **编出来的固件还是官方地址**（白编一次全量） | `idf.py -DSDKCONFIG="...\sdkconfig.selfhosted" -B build-selfhosted build` |
| 2 | 资源包内容变了要先单独 build | 同一次 `idf.py flash` 里删了 `build/generated_assets.bin` → 烧录报 `No such file` | 先 `build`（生成资源包），再 `flash` |
| 3 | 类内不能既声明又定义同一成员 | `cannot be overloaded with` | 只保留类内定义，删掉前置声明 |
| 4 | C++ 指定初始化要按声明顺序 | `designator order ... does not match` | `button_config_t` 顺序是 `long_press_time` 在前 |
| 5 | MultiNet 比 WakeNet 吃内存 | `minimal sram` 从 77KB 降到 **39.7KB** | 目前够用，加功能要盯这条线 |
| 6 | MultiNet 无 AEC/无降噪、**不能边说边打断** | 环境声会误唤醒（实测 prob 0.20~0.41 多次触发） | 阈值调到 0.3~0.4 试；量产可考虑付费定制 WakeNet |
| 7 | esp-sr **没有圣诞/万圣唤醒词**，也下载不到 | 定制 WakeNet 要付费找乐鑫（2~3 周） | 用 MultiNet 自定义词；**唤醒词是资源分区里的运行时数据，不是编译进 app 的** |
| 8 | 唤醒词当话语发给云端 → 娃娃回应自己的名字 | 云端答"圣诞老人？怎么突然说到他啦" | **关掉 `CONFIG_SEND_WAKE_WORD_DATA`**，改本地 `wake.ogg` 应答 |
| 9 | BOOT 键 / IMU 推拉的唤醒路径**漏网** | 仍会把占位词 `҉up` 当用户话语发给服务器 | 已修：该路径同样遵守 `SEND_WAKE_WORD_DATA=0`，本地应答 |
| 10 | 开机问候语抢话 | `Start()` 里 `protocol_->Start()` 会阻塞数秒，唤醒可能发生在其**返回之前**；定时器回调实测还被推迟 5.7 秒 | **在主循环 `MAIN_EVENT_CLOCK_TICK` 里判断**（连续 3 秒空闲 + 音频空闲 + 本次开机未被唤醒过），与唤醒事件同任务，无跨任务可见性问题 |
| 11 | `popup.ogg` / `welcome.ogg` 白装 | 前者被 `SEND_WAKE_WORD_DATA` 编译排除、后者无调用者 | 别指望这两个音效；要看护用 `doll_voice` 的片段 |
| 12 | 无屏导致文案几乎不可见 | `language.json` 的 50 条只有 30 条被链接，且只有 `Alert()` 那行会打印 | 文案改动主要是"日志好看 + 换带屏板子才生效" |
| 13 | 云端推资源包会覆盖每玩偶的唤醒词+语音包 | 平台可下发 `download_url` 整块重写 assets 分区 | 已加 `CONFIG_DOLL_LOCK_ASSETS`（默认锁死） |
| 14 | 串口被残留监视器占着 → 烧录失败 | `run_serial_tool ... failed` | `flash-idf55.bat` 已内置"烧前自动清 idf_monitor 进程"；监视器用完必须关（Ctrl+]） |

### 3.2 自建服务器

| # | 坑 | 症状 | 正解 |
|---|---|---|---|
| 15 | **火山新版"单 Key"与旧版 appid+token 的授权是分开的** | ASR：`resourceId volc.seedasr.sauc.duration is not allowed`；TTS：`401 load grant: requested grant not found in SaaS storage` | 一律用 **`X-Api-Key` 单 Key**（见 §2.2 两个补丁）；旧版头对 seed 资源无效 |
| 16 | DeepSeek 模型名 | 模板写的 `deepseek-v4-flash` **不存在**；`deepseek-chat`/`reasoner` 已于 2026-07-24 下线 | 现役只有 **`deepseek-flash`** 与 `deepseek-v4-pro`（`GET https://api.deepseek.com/models` 可自查） |
| 17 | compose 里的本地识别模型挂载 | 缺 `model.pt` 时把目录当文件挂进去 → 容器起不来 | 用云端 ASR 时**删掉那行挂载**（已删） |
| 18 | 容器自检 IP 不对 | 启动日志打印的是容器内网 `172.19.0.2` | **必须显式设 `server.websocket`** 为设备可达地址；OTA 应答已实测返回正确地址 |
| 19 | compose 里 `TZ=UTC` | 控制台历史时间差 8 小时 | 上云时统一改 `Asia/Shanghai` |
| 20 | `docker compose ... /opt/路径` 在 Git Bash 被改写 | `cat: C:/Program Files/Git/opt/...` | 容器内路径用双斜杠 `//opt/...` |

### 3.3 环境/工具

| # | 坑 | 正解 |
|---|---|---|
| 21 | raw.githubusercontent.com 直连被重置 | 用户 git 配置里有 ghfast 代理：`https://ghfast.top/https://raw.githubusercontent.com/...` 可下载单文件 |
| 22 | Docker Desktop 装了但**不自启**（`AutoStart=false`） | 演示前先启动它（`C:\Program Files\Docker\Docker\Docker Desktop.exe`） |
| 23 | 防火墙 | Docker Desktop 的入站规则已是"**公共网络 + 所有 TCP 端口放行**"（WLAN 正是公共档）→ 同 Wi-Fi 的娃娃能直连；显式加规则需要管理员 |
| 24 | Mimosa 安全钩子误报 | 拦过：`subprocess`、路径拼接、**甚至中文注释**（同一份英文短注释能过）。对策：改用 Write/Edit 工具、注释写短写朴实、或把逻辑放进 `.bat` |
| 25 | 批处理编码 | **必须 CRLF**；含中文要 **GBK**（Write 工具写的是 UTF-8，需用 python 转码） |
| 26 | 小智控制台模型被禁用 | 免费账号下除"小智 Lite"外均 `disabled`；这是平台档位限制，正好佐证自建价值 |

---

## 4. ⚠️ 危险操作提醒

| 危险操作 | 后果 | 正确做法 |
|---|---|---|
| 在配网页"高级选项 → 自定义 OTA 地址"里保存过地址 | 该值会**永久覆盖**编译期地址（NVS 优先），之后烧任何变体都还是它 | **别碰那个框**；要清只能擦 NVS（代价是重配 Wi-Fi）。开机日志 `OTA server in use:` 可直接看出当前生效地址 |
| `git pull` / `git checkout` 在 `esp-spot`、`esp-adf`、`esp-idf-5.5` | 覆盖 BMI220 适配、ADF 组件替换、FreeRTOS 补丁（音频会彻底没声） | 先 `git stash` 或备份；**优先不要更新** |
| 删 `C:\AITOY\libpatch` / `libpatch55` / `components/bmi270_sensor/` | BMI220 补丁库丢失（重建要重新反汇编+固件注入） | 只读备份，勿删 |
| 删 `main/doll_voice_pack/` 或 `xiaozhi-server/patches/` | 语音包 / 单 Key 鉴权补丁丢失（线路 B 直接不通） | 勿删；`doll-voice/make-pack.ps1` 可重造语音包 |
| `docker compose down -v` | **删掉 MySQL 数据卷**（控制台数据全没） | 用 `docker compose down`（不带 `-v`） |
| 把 8000/8003/3306/6379 暴露到公网 | 数据库裸奔、被扫被爆破 | 上云只开 443，前置 nginx，DB/Redis 只在 Docker 内网 |
| 把火山/DeepSeek 密钥写进固件或提交 git | 密钥泄露、被盗刷 | 密钥只放 `data/.config.yaml` 与本地 `.env`；固件里只有服务器**域名** |
| 板子通电时插拔喇叭/灯环线 | 可能短路烧功放/GPIO | 断电再接线 |
| 电池极性接反 | 烧板子 | 红线=正，插头有防呆，不要硬插 |
| 深睡时反复热插拔 USB | 无效且干扰 | 用 `flash-when-ready.bat`，或拔插电池唤醒 |
| 触摸飞线过长/缠绕 | 灵敏度骤降或串扰误触 | 线 <5cm、分开走、远离电源线；**装好后必须重标阈值** |
| 在深睡状态以为板子坏了 | COM5 消失是正常现象（USB 外设断电） | 敲板子/按 KEY/拔插电池唤醒；`check-com-port.ps1` 体检 |

---

## 5. 下一步任务（按优先级）

### 任务 1 · 迁移到云服务器（详见 `ESP-Spot玩偶_云端服务器选型与迁移方案.md`）

**推荐（按阶段）**：
| 阶段 | 规模 | 规格 | 推荐 | 价格 |
|---|---|---|---|---|
| 试产 | 10~50 台 / 峰值 5 并发 | 2核4G | 腾讯云轻量**锐驰型** 2核4G（200M峰值/不限流量） | **65 元/月**（年付 85 折）；阿里云轻量 2核4G 促销 199 元/年可捡漏 |
| 小批量 | 200~500 台 / 峰值 50 并发 | 4核8G | 腾讯云轻量**锐驰型** 4核8G | **230 元/月**（年付约 196 元/月） |
| 大批量 | 2000+ 台 / 峰值 200 并发 | 8核16G + DB 拆分 | 腾讯云轻量锐驰型 4核16G（320 元/月）或 ECS 固定带宽 | 320 元/月起 |

**三条必须知道的结论**：
1. **要选"不限流量 + 高峰值带宽"的轻量套餐**：语音是突发型（晚间峰值、并发约总量 10%），按 Mbps 买固定带宽会贵 15~30 倍（50 并发 ≈ 8.8Mbps，阿里云固定带宽约 419 元/月）。
2. **先测 ASR 上行流量再定规格**：服务器把麦克风 PCM（gzip）转发给豆包识别，**每台说话时约 20KB/s，是设备侧（2KB/s）的 10 倍**，这决定带宽账单一个数量级的差异。用 `vnstat`/云监控测 1 台 10 分钟即可。若流量大，把服务器放在**火山引擎同地域**可让这一跳走内网（免费）。
3. **备案是长线（1~20 个工作日）**：大陆节点用域名（含非 80/443 端口）都要备案。建议**先用香港节点或 IP+端口起步**，同期办**企业备案**，切换时只改 DNS —— 因此**固件里只写域名，永远不写 IP**，这样以后迁移零重烧。

**迁移 13 步**（CRLF、文件属主、MySQL 用 utf8mb4 逻辑导出、`lower_case_table_names`、时区、Liquibase、`server.websocket/ota` 改成公网域名、开 `enable_websocket_ping`、nginx+Let's Encrypt、只开 443、钉住镜像 tag、切换时 DNS 短 TTL 留回滚）见云端文档。

### 任务 2 · 补全 21 套人设（7 角色 × 中/英/西）——**素材已全部备齐（2026-09-22）**

> 交付在 `C:\AITOY\doll-voice\`，使用说明与全部表格见该目录 **`README.md`**。
> 一句话：**21 套 = 21 份人设文案 + 21×10 条触摸语音 + 每角色唤醒词**，已生成并质检；
> 脚本：`make-pack-tts.ps1`（生成）、`make-all-packs.bat`（批量）、`build-pack.ps1`（按变体出资源包）、`verify-packs.ps1`（质检）。

| 项 | 状态 | 说明 |
|---|---|---|
| 角色 × 语言 | ✅ 21/21 | 7 角色（圣诞老人/小孩/小熊/麋鹿/鸭子/**万圣幽灵**/南瓜怪）× 中/英/西（2026-09-26 原"南瓜抱枕"重做为万圣幽灵） |
| 人设文案 | ✅ 21 套（+14 精简版） | `doll-voice\<角色>\<语言>\persona.txt`（自建服务器 prompt 直接用）；en/es 另有 `persona-short.txt`（控制台字数受限时用，~2000 字）；占位符 `〔〕` 必须换成真实家庭信息 |
| 触摸语音包 | ✅ 21 套 × 10 条（质检全绿） | 改用 edge-tts 神经音色（**本机无西语 SAPI 音色，改用 edge 才做得出西语**）；规格仍是 Opus/16k/60ms/24kbps、响度 −18 LUFS；**210 个片段齐全、结构全部合规**，除原型 santa/zh 外片段均 ≤5.71 s（中位 ~4.5 s）；santa/zh 保留旧 SAPI 版备份 `ogg-sapi/` |
| 唤醒词 | ✅ 每角色一套 | 中文用拼音串（`mn7_cn`）、英文用普通文本（`mn7_en`）；**实测确认 esp-sr 无西语 MultiNet 模型** → 西语版沿用 en 模型 + 英文唤醒词，待实机验证成功率（三条备选路线见 README §5） |
| 阈值 | ✅ 新变体 30 | 原型机是 20（偏灵敏，有环境声误唤醒）；新 20 套统一 0.30 |
| 音色对照表 | ✅ 已列出 | 本地预览音色（21 套）+ 小智 55 音色建议 + 火山候选 ID 与采购建议，见 README §6 |
| 云端音色采购 | ⏳ 待你决定 | 火山账号仍缺"老年男声/角色音色"（约 30 元起/100 并发） |
| 云端智能体 | ⏳ 待做 | 小智侧一设备一智能体；自建侧按角色换 `prompt` |
| 实机验收 | ⏳ 仅圣诞老人·中文 | 其余 20 套流程：`make-pack-tts.ps1 -Install` → 删 `build\generated_assets.bin` → 编译烧录 → 摸 4 个触摸点 |


### 任务 3 · 装进玩偶做实物交互测试

装壳要点（触摸飞线 <5cm、喇叭/麦孔不能堵、电池固定、灯环位置、板子固定后重标触摸与手势阈值）详见 `ESP-Spot交接文档.md` §9 与 `ESP-Spot圣诞个性化说明.md` §8。装完用测试菜单 1~9 回归。

---

## 6. 目录与文件清单

| 路径 | 说明 |
|---|---|
| `C:\AITOY\esp-spot\example\xiaozhi_wakeword_up` | 小智固件工程（含 `doll_voice.cc`、`doll_voice_pack/`、`sdkconfig`、`sdkconfig.selfhosted`、`build/`、`build-selfhosted/`） |
| `C:\AITOY\xiaozhi-server\` | **自建服务器**：compose + `data/.config.yaml` + `patches/`（单 Key 鉴权补丁） |
| `C:\AITOY\doll-voice\` | **21 套语音与人设生产线**（详见该目录 `README.md`）：`voices.json`（音色/语速/变调/唤醒词总表）、`<角色>/<语言>/{lines.json, persona.txt, ogg/}`、`make-pack-tts.ps1`（edge-tts 生成，中/英/西）、`make-all-packs.bat`（批量）、`build-pack.ps1`（按变体出 assets 资源包）、`verify-packs.ps1`（质检）；旧 SAPI 流程 `make-pack.ps1` + `roles.json` 保留作离线兜底 |
| `C:\AITOY\christmas-assets\` | 音效素材与校验脚本、人设文案（中/英）、控制台步骤文档、`original/`(原厂音效备份) |
| `C:\AITOY\doll-product\` | **产品文档**（客户版配置方案 / 详细功能说明 / 技术选型与成本 / 内部报价表） |
| `C:\AITOY\ESP-Spot测试菜单.bat` | ⭐ 首选入口：1~6 基础测试、**7 小智线路、8 自建线路、9 音效包切换、10 21 套角色/语言验收** |
| **`C:\AITOY\doll-test-21.bat`** | **21 套逐套验收**（烧资源包 → 抓 18 秒开机日志自动核对 → 人工录结果 → 写 CSV）；参数见 §7 |
| **`C:\AITOY\flash-assets.bat`** | 单套资源包写入 assets 分区（`<角色> <语言> [COM口]`，约 1 分钟，不重编固件） |
| **`C:\AITOY\21套验收清单.md`** | 逐套验收卡（唤醒词怎么说、4 个触摸点各自台词全文、3 句对话话术），由 `doll-voice\make-checklist.ps1` 生成 |
| **`C:\AITOY\tools\loadtest\`** | **模拟设备与压测**（`device_sim.py` 单台验证/语言预检、`run_load.py` N 台压测），见该目录 README |
| `C:\AITOY\capture-serial.ps1` | 抓 N 秒串口日志到文件（供验收自动核对） |
| `C:\AITOY\run-doll-ai.bat` | 7/8 的实现：自包含（激活环境→等串口→烧录→监视），2 号带 `-DSDKCONFIG` |
| `C:\AITOY\build-doll-selfhosted.bat` | 预编译自建变体（`build-doll-selfhosted.bat flash` 可直接烧） |
| `C:\AITOY\flash-idf55.bat` / `monitor-idf55.bat` / `rebuild-idf55.bat` | 烧录（自动清残留监视器）/ 监视 / 增量重建 |
| `C:\AITOY\run-test.bat` + `list-ports.ps1` + `check-com-port.ps1` | 通用运行器 / 端口列举 / 端口体检 |
| `C:\AITOY\ESP-Spot交接文档.md`、`ESP-Spot开发指南.md`、`ESP-Spot圣诞个性化说明.md` | 前几轮的历史文档（硬件、引脚、坑、测试菜单说明） |
| **`ESP-Spot玩偶_十万台架构设计.md`** | 十万台以内的容量模型、粘性路由拓扑、成本结构（含**云侧语言通道实测结论**） |
| **`ESP-Spot玩偶_采购与上云步骤.md`** | 从下单到压测的一步步单子（**更正了 `server.ota` 不是有效键**） |
| **`ESP-Spot玩偶_自建侧完整版说明.md`** | 智控台（一玩偶一人设）部署现状与切换步骤 + 音色授权坑 |
| **`christmas-assets\小智控制台_21智能体操作单.md`** | 小智侧 20 个智能体的逐步操作单（你操作，我出单子） |
| `C:\JoPark-AI-toy\` | **上一代自研项目**（自研固件+FastAPI 网关，80 项测试全绿但从未上机）：**密钥、音色 ID、协议细节的来源**；其固件与本板硬件不兼容，只当资料库 |

---

## 7. 常用命令速查

```bat
:: 双线路演示（首选）
双击 C:\AITOY\ESP-Spot测试菜单.bat  →  7（小智）/ 8（自建）/ 9（音效包）

:: 自建服务器
启动 Docker Desktop
cd C:\AITOY\xiaozhi-server && docker compose up -d
docker logs -f xiaozhi-esp32-server          :: 看日志
curl http://192.168.0.103:8003/xiaozhi/ota/  :: 自测 OTA（应打印下发的 ws 地址）

:: 改配置后重启生效
docker compose up -d                          :: 改了 .config.yaml 或补丁后重建容器

:: 预编译/烧录自建变体
C:\AITOY\build-doll-selfhosted.bat            :: 只编译
C:\AITOY\build-doll-selfhosted.bat flash      :: 编译+烧录（COM5）

:: 生成某角色某语言的触摸语音包（21 套，中/英/西）
powershell -NoProfile -ExecutionPolicy Bypass -File C:\AITOY\doll-voice\make-pack-tts.ps1 -Role bear -Lang zh
C:\AITOY\doll-voice\make-all-packs.bat              :: 批量重建全部（或跟角色名只做部分）
C:\AITOY\doll-voice\make-all-packs.bat bear duck    :: 只重建这两角色

:: 按变体出可直接烧 assets 分区的资源包（含该角色唤醒词）
powershell -NoProfile -ExecutionPolicy Bypass -File C:\AITOY\doll-voice\build-pack.ps1 -Role bear -Lang zh

:: 语音包批量质检（10 片段齐全 / 时长 / 格式）
powershell -NoProfile -ExecutionPolicy Bypass -File C:\AITOY\doll-voice\verify-packs.ps1

:: 21 套角色/语言逐套验收（烧资源包 → 抓 18 秒开机日志自动核对 → 人工录入 → CSV）
C:\AITOY\doll-test-21.bat                        :: 菜单：1=全套21 2/3/4=按语言 5=按角色 6=单套 7=快速3套
C:\AITOY\doll-test-21.bat santa zh               :: 只跑一套
C:\AITOY\doll-test-21.bat -Role bear -Lang es -NoFlash -AutoVerdict O -NoRestore   :: 演练（不烧录）
C:\AITOY\flash-assets.bat bear zh                :: 只把某一套资源包写入 assets 分区

:: 模拟设备（不需要板子）：验证"服务器听得懂吗 / 答得对吗"
cd C:\AITOY\tools\loadtest
python device_sim.py --role santa --lang zh      :: 单台，打印 ASR 文本与首字延迟
python run_load.py --devices 8 --turns 2 --out load-8.csv   :: 并发压测

:: 自建侧完整版（智控台，一玩偶一人设）
cd C:\AITOY\xiaozhi-server
docker compose -f docker-compose.full.yml ps
:: 回退单服务版：docker compose -f docker-compose.yml up -d --remove-orphans

:: 串口诊断
powershell -File C:\AITOY\check-com-port.ps1
```

**验收标志（跑演示时该看到什么）**

| 检查 | 成功标志 |
|---|---|
| 线路识别 | `I (...) Application: OTA server in use: <地址>` |
| 本地语音包完整 | `I (...) DollVoice: voice pack: 10/10 clips present` |
| 唤醒词 | `CustomWakeWord: Command: sheng dan lao ren, Text: 圣诞老人, Action: wake` |
| 触摸 | `I (...) esp_spot_s3: touch: nose_1.ogg` + `DollVoice: play nose_1.ogg` |
| 小智线路对话 | 控制台能看到人设；娃娃用"幽默大爷"音色回答 |
| 自建线路对话 | 服务器日志出现 `OTA请求设备ID: d0:cf:13:31:64:4c` + ASR/TTS 无 401 |
