# AITOY 状态总表（单一真源）

> **2026-10-13 夜中文灯控补齐**：云端中文自然表达路由补丁8f6be13e…已部署，本地源码同sha同步。用户短复测“完美通过”：长句蓝/红、礼貌长句蓝、关灯与后续普通聊天正常；串口session3a46a432…命令段无闲聊TTS。中文本轮收口，下一步先中文兔子计算/日期/倒计时工具试用，再英文/西语及全量推广；装配收音与长期稳定性不因本次功能通过而提前标绿。

> **2026-10-13 夜录音取证**：真实上行录音已回传，云端观察点已恢复关闭态。1006帧音频与1006条VAD逐帧完整关联，四工件SHA匹配；用户确认本轮一米“故事请求”“继续讲”均有回应，随后听检未改音量的原录音，确认略小声但句子完整、未截断。本轮未复现之前的漏字，暂保持增益/VAD/ASR；装壳/填棉与长期稳定性仍待验。详见 [本轮离线分析](中文兔子_一米录音分析_20261013.md)。

> **2026-10-13 晚接手快照**：见 [Codex 接手记录](交接_20261013_Codex接手.md)。现有本地角色/资源为 **59 角色、177 套**；云端万圣 D2 已入库，路 B 公网智控台已上线，App 无板测试报告 155 全过。当前主线是 **rabbit_r26 三语云端真板正式复测及间歇无响应定位 → App 真机历史/记忆验收 → 展位约 60 台流水线**。本轮重新核验：24 档固件门禁、灯光词表门禁、177 包内容门禁全过；不代表真板验收完成。以下带日期条目和旧正文数字保留历史沿革，当前状态以本快照关联的真源/证据为准。

> 2026-10-13 下午 **板侧 C1/C2/C3 完成 + 补丁入库**：**C1** 修复 `build-test-profile.bat` 自检 6/6 假失败（`findstr /x` 对 LF-only 行尾的 `sdkconfig.console-test-v1b` 恒不命中 → 改 `/r` 锚定；单档 en-bear_teddy 复现 + 无编译隔离验证）后 24 档全量重编 **24/24 全绿**（`--jobs 2`）。**C2** 门禁三连全过（check-profile-bins 24/24 · check-sensitivity PASS14/FAIL0/SKIP1[MySQL 段因 Docker 关闭] · check-lighting-phrases OK）；顺带修复唤醒词表滞后——`aitoy_wake_words.json` 用真源工具重生成 = **wake-177**（177 条/91 键，sha `b78224c5…`，与云端 B3 现役表逐字节同源）。**C3** 发光款灯圈落地启动：rabbit_r26 行 `led=8x8`（IO8×8；代码级自启灯效引擎+限亮 24，`esp_spot_board_push.cc:1094` 条件编译），zh/en 定向重编 + 门禁复跑 `led=8x8` OK；其余 9 款随产品立项预置。**入库 commit `cd83e64`**（16 文件：sitecustomize v10 收编 + cost_guard v2 + lighting/reply_limit/connection + wake-177 表 + 判据修复 bat + tools 三件 + README 对照表）。云端同日下午：候选 6 竞态修复闭环（三语复跑 9/9 单次通过）、天气插件凭据（sitecustomize v10）部署 + 三语抽查 6/6、安全中心两条"非常用地登录"经全量审计定性误报（我方密钥/动态出口）。**本地环境同日下午恢复并补全**：Docker 重启四容器健康 + 门禁第 7 段补跑 **PASS 15 / FAIL 0 / SKIP 0**（七段全绿终态）+ **本地天气补丁（同款 sitecustomize v10 + `data/aitoy_weather.json` 两键）落地**——五项验证：注入日志 ✓ / 容器内双钩子 ✓ / 和风直连 200·广州 ✓ / 真实调用返回北京天气文案 ✓ / 四容器健康 ✓；`.gitignore` 加固防 key 入库；凭证文件 ACL 已收窄至仅当前用户（icacls，容器可读性复验 200）。执行权归属：本地天气=板侧线自办（云端=harness）。

> 2026-10-13 **万圣 9 角色批次制作完成**：文案 54 文件 + 音色定案（试听两轮通过，含"共用音色"双巫婆）+ voices.json 50→**59 角色** + BGM 万圣池轮转 + 录音 27 槽（27×12 条 ogg）+ 打包 27 包（82.93MB）+ **内容门禁 177/177 ALL OK** + 用户试听"没有问题"。菜单编号 a-17~a-25 自动就位。云端上云流程见大同步方案批次 D2。**大同步（批次 B/C/D2 + 两轮验证）前置全部就绪，待发车。**

> 2026-10-13 凌晨 **三语验收全清 + 灯光路由上云**：63:d4 依次过 zh→en→es（云端人设对话 / 云端口令静默执行 / 本地离线链 / 150 字按句收尾 / 错语言反例）；**云端已上"灯光路由批次"**（aitoy_lighting.py 新增 + receiveAudioHandle/REDACTED/connection.py 合入；sha 全对、可回滚 9al）+ 150 字上限（10-12 夜）；板子走 MiFi（MIFI-37FA）连云端，链路回合 ~1.1s、无卡段。**下一步=大批量上云**（正式方案 `_tmp/cloud-expo-20261015/docs/大批量上云方案_正式_20261012.md`；0:04 起跑 10 路 30 分钟轮验证）。**万圣 9 角色**：文案 54 文件 + 音色定案 + voices.json 入册 + BGM 分配完成，待录音（regen 流水线就绪）。详见 [_tmp/v6-tune-20261011/trilingual-acceptance.md](../_tmp/v6-tune-20261011/trilingual-acceptance.md)。

> 2026-10-12 控制语音中文化完成并验收：云端语言隔离（`LIGHT_GROUPS` en=67/zh=52 词形、guard 文案按语言、热词按语言 `hotwords_for`）与**单次回复 500→150 字**已在本地方言容器生效（容器内断言验证）；板侧 `custom_wake_word.cc` 新增 cn 本地词表（**拼音 20 条**：开灯/关灯/六色灯/亮一点/暗一点/呼吸灯/颜色轮换/灯圈自动模式/交替闪烁/流水灯/心跳灯/爆闪/彩虹呼吸/分区双色，`revision=5`），r6 固件 `lamp-cn-r6-pinyin.bin` SHA `5e1a15e9…` 上板；**本地 20 条 + 云端 + "lights on" 反例（待机不响应）三组用户实测全部通过**。门禁（`tools/check-lighting-phrases.py`）扩展语言隔离断言。云端同步批次随迁移后执行；推广 149 套未做。详见 [_tmp/v6-tune-20261011/zh-control-batch.md](../_tmp/v6-tune-20261011/zh-control-batch.md)。

> 2026-10-11 晚 光圈中文版上板并验收通过：63:d4 已烧 `lamp-cn-r4-ring8.bin`（SHA `57fe737a…`，CN multinet + r4 词表 + 2.25x + WS→111）+ `gnome_r10-zh` 资源包，绑定 `ag_gnome_r10_zh`（回读确认）；开机证据 `Command: sheng dan xiao ai ren / 圣诞小矮人`、`mn7_cn`、`IDLE@6450ms`、IO14 照常隔离、无 panic；用户实测"完美通过"。中文板本地灯光词表尚未装（设计如此，下一步"控制语音中文化"落地），中文口令走云端。详见 [_tmp/v6-tune-20261011/flash-cn/STATE.json](../_tmp/v6-tune-20261011/flash-cn/STATE.json) 与 [中文版小节](../_tmp/lighting-stability-20261010/NOTES.md)。

> 2026-10-11 v6 灯圈试验版验收通过：本地栈已在成本护栏保护下恢复（账本 cost-usage.sqlite3 已记账 TTS 242/20000、ASR 50s/3600s，护栏在运行容器生效）。v6 串口证据：名字 0.284 一次命中（到开口 690ms）、red light 0.126 贴线 applied、lights off 0.881 applied，用户两次确认成功。v6 定稿为当前试验版，仍不推广 149 套、不纳入云迁移。短口令现场用完整说法。详见 [v6 定稿记录](../_tmp/lighting-stability-20261010/NOTES.md)。

> 2026-10-09 全150套统一发布完成：触摸0.045、唤醒0.14、本地接管v3；28份构建产物与150真实菜单严格核对通过。正常角色烧录使用菜单1/5/15；详见[发布说明](../artifacts/统一发布_20261009/README.md)。光圈8灯尚未并入。

> 2026-10-09 追加：63:d4已保留本地接管v3，用户确认触摸/BGM互相打断及触摸词之间接管正常；唤醒按要求0.18→0.15→0.14微调，最后值已启动核对；冷启动及通道关闭后直接叫名均实测通过，无需KEY启动。见[调整记录](排查_20261009_本地互相打断与唤醒微调.md)。

> 2026-10-09 最新：COM10 / 63:d4裸板五触摸通道（含IO14）与麦克回录检查通过，已按用户选择保留圣诞小熊0.045完整验收版，应用/资源写入及启动核对通过，待实物验收。详见[本次记录](排查_20261009_姜饼人板硬件与完整烧录.md)。

> 2026-10-08 记录：新板64:f4的5个触点在0.045微调版已获用户确认，但麦克输入仍异常；旧板64:4c的4个触点与中文圣诞老人云端对话可用，IO14仍隔离。已纠正单次500字与每日额度的混淆：每日额度0，单次回复硬上限500。上一轮24/24重编不代表本轮0.045与优先级v2已全量验收。详见 [本次排查记录](排查_20261008_触摸失效与工作流程.md) 和 [本轮续记](排查_20261008_触摸微调与单次回复限制.md)。

> 生成：2026-10-06 · 维护规则：**先改真源，再改这里**。数字只在真源里产生，本文只做投影；
> 历史文档里与本文件冲突的数字，以本文件 + 真源为准。

## 0. 一句话现状

50 角色 × 3 语 = **150 套**玩偶语音；云端用本机 docker 自建，库里 **150 智能体 / 305 音色 / 5 台设备**；
固件产品化改动已于本日**首次入库**（esp-spot 分支 `aitoy/doll-productization`）；
正式产品板未到货 → **上云暂缓**，但准备工作按批次推进。
工作区体积（批次 3 后）：**8,780.4 MB → 2,675.6 MB**（净减 5.96 GB，明细见 §4.3）。
资源包（`doll-voice\packs\`）在 2026-10-05 的清理轮里被整批误删，本日已**全量重打：150 个 / 454.73 MB**，
逐包内容与 `voices.json` 校验一致（135 个与 10-02 基线逐字节同尺寸，其余 15 个是 10-05 新增产品）—— 明细见 §4.6。

## 1. 现役数字（唯一口径）

| 项 | 现役值 | 真源 |
| --- | --- | --- |
| 角色数 | **50** | `doll-voice\voices.json` 顶层键 |
| 语音套数 | **150** = 50 × 3 语（zh/en/es） | 同上 |
| 每套片段 | 15 条固定语音 + 3 条 BGM（BGM 角色级、三语共用） | `doll-voice\<角色>\<语言>\lines.json`、`<角色>\bgm\` |
| 云端智能体 | **150**（`ag_<角色>_<语言>`） | MySQL `ai_agent` |
| 云端音色池 | **305** | MySQL `ai_tts_voice` |
| 已注册设备 | **5** | MySQL `ai_device` |
| 容器 | **4 个 Up**：`xiaozhi-esp32-server` / `-web` / `-db` / `-redis` | `docker ps` |
| 端口 | 8000 设备语音 WS · 8002 智控台+签到+OTA · 8003 视觉辅助；3306/6379 **只在容器内网** | `deploy\docker-compose.cloud.yml` |
| 固件灵敏度档 | **v1b**（touch 0.045 / sens9 / 音量100 / wake0.14 / 本地接管v3）= FINAL | `tools\touch-levels.txt` |
| 固件产品档 | **12 行 / 12 个档位 tag**（10 款产品 + `cookie_r25_bgm` A/B 档 + `bear_r33t` 试验档） | `tools\touch-profiles.txt` |
| 工作区当前固件 | `console-cn` + 档位 `skeleton_r31` | `.flashed-firmware.txt` / `.flashed-profile.txt` |
| 资源包 | **150 个 / 454.73 MB**（50 角色 × 3 语；含 10-05 新增 5 款产品） | `doll-voice\packs\` + `doll-voice\_packs-summary.csv`；验收 `doll-voice\verify-pack-contents.py` |
| 机器狗线 | App 侧 151 测试全绿；固件**未上板验证** | `app\robotdog\ToyDogUnified_ESP32S3\ToyDogUnified\` |

⚠️ 任何写 **45 角色 / 135 套 / 21 智能体 / 90 槽** 的文档都是历史残留（清单见 §5）。

## 2. 五块测试板

| MAC | 台账登记角色 | 云端绑定 | 判定 |
| --- | --- | --- | --- |
| `d0:cf:13:31:64:48` | santa_r05（圣诞老人） | `ag_santa_r05_zh` | ✅ 一致 |
| `d0:cf:13:31:64:4c` | **elf（圣诞精灵）** | `ag_bear_zh` | ⚠️ 绑定疑似写错：台账与对账 CSV 都登记为 elf，绑定却是「基础款小熊」 |
| `d0:cf:13:31:64:f4` | bear_r08（圣诞小熊） | `ag_bear_r08_zh` | ✅ 一致 |
| `d0:cf:13:31:63:d4` | bear_r08（圣诞小熊，原姜饼人板） | `ag_bear_r08_zh` | ✅ 2026-10-09按用户选择改烧，待实物验收 |
| `d0:cf:13:31:65:38` | rabbit_r26（台账） | `ag_skeleton_r31_zh` | ⚠️ 台账滞后：该板已改烧 `skeleton_r31`（骷髅黑毛小鬼），与负责人口述的 5 块一致 |

补充（2026-10-06 实测修正）：`Get-PnpDevice -Class Ports` **不加 `-PresentOnly` 会把幽灵设备一起列** —— 共列 8 个（COM3~COM10），但当时**只有 1 块板插着**：在场仅 `COM8`（`present=True status=OK`，即 `65:38`），其余 7 个（COM5/7/9/10 的 ESP32-S3 与 COM3/4/6 的 CH340）都是以前插过的残留（`present=False status=Unknown`）。探针已改成 `-PresentOnly`（`tools\find-com-port.ps1`、`tools\find-board-mac.ps1`），`check-com-port.ps1` 的第 2/3 节现在把「在场」与「残留」分开列。上面这张表里 5 块板是**台账身份**，不代表此刻都插着。
受保护板 = `64:4c`；脚本默认拒绝烧它，需 `AITOY_ALLOW_PROTECTED=1` 才放行。

## 3. 真源索引（要查什么看哪里）

| 主题 | 真源 | 注意 |
| --- | --- | --- |
| 角色 / 引擎 / 音色 / 语速 / 变调 | `doll-voice\voices.json` | 改完必须跑 `doll-voice\make-voice-fx.py` 同步 `xiaozhi-server\patches\voice_fx.json` 并清 Redis |
| 每角色人设 | `doll-voice\<角色>\<语言>\persona.txt` | en/es 另有 `persona-short.txt`，zh 无 |
| 每套语音片段清单 | `doll-voice\<角色>\<语言>\lines.json` | 16 条固定键，与固件 `main\doll_voice.cc` 对齐 |
| 触摸档位 | `tools\touch-levels.txt` | 6 档，`v1b` 为 FINAL |
| 产品档（引脚→功能） | `tools\touch-profiles.txt` + 固件 `main\boards\esp-spot\config.h` 的 `DOLL_PAD_TABLE` | **两处真源，必须一致**；`tools\check-profiles.ps1` 负责比对 |
| 设备身份 | `测试板台账.md`（当前）+ `批量烧录对账.csv`（历史流水） | 台账会滞后，烧录后同步 |
| 端口 / MAC 探测 | `tools\find-com-port.ps1`、`tools\find-board-mac.ps1` | 唯一实现，不要另写 |
| 云端配置 | `xiaozhi-server\data\.config.yaml` + MySQL（`ai_model_config` / `ai_agent` / `ai_tts_voice`） | 配方表 `patches\voice_fx.json` |
| 口令 | `deploy\.env` + `xiaozhi-server\.env`（两份必须一致） | 云端真源是 `deploy\.env`，经 `export-local.ps1` → `out\.env` → 服务器 `/opt/xiaozhi/.env` |
| 私密材料 | `C:\Users\26922\.aitoy-secrets\` | 已搬出工作区：Android 签名口令、含明文 Key 的历史 SQL |
| 云端部署 | `deploy\01-init-server.sh` → `02-deploy-stack.sh` → `set-cloud-address.ps1` | 库里已有数据时默认**不导库**，`IMPORT_DB=force` 才重导 |
| 详细真源索引 | [`docs\真源索引.md`](真源索引.md) | 每个真源「谁在读它 + 已知坑」，比本节更细 |

## 4. 2026-10-06 已执行（批次 0）

| 项 | 动作 | 结果 |
| --- | --- | --- |
| P2-1 | `_tmp\keystore密码.txt` → `.aitoy-secrets\`；`app\进度与交接_App侧.md`、`app\CLAUDE.md` 指针同步 | 已校验与 `key.properties` 逐字符一致；目录 ACL 仅当前用户 |
| P2-2 | `_archive\老文档\seed_agents.backup-20260926.sql`（含 36 处明文 Key）移出工作区 | 已移入 `.aitoy-secrets\_archive\` |
| P2-3 | 6 处明文口令收敛为 2 个 `.env`（compose 用 `${VAR:-默认}`） | `docker compose config` 两个文件均 exit 0、零未解析变量、与现役容器值一致 |
| P0-3 | esp-spot 首次入库：分支 `aitoy/doll-productization`，两次提交 `51a63aa`（保护性固化全部未提交改动）+ `06bba7b`（修 `tap_ctrl` 组件依赖）；tag `doll-productization-20261006`；离线 bundle 在 `_archive\esp-spot_doll-productization-20261006.bundle` | master 仍 `39892fe`，与 origin 差 `0 2`（**未推 origin**）；`build` / `.mimosa` / 248 个预编译 `.a` 全部零入库；`tap_ctrl` 已用 IDF 5.5 实编通过 |

### 4.1 2026-10-06 第二批（批次 1 · P0-1 端口 / MAC 探测）

| 项 | 动作 | 结果 |
| --- | --- | --- |
| P0-1 | `tools\find-com-port.ps1` 加第三来源 `Get-PnpDevice -Class Ports` + 5 个失败分类码；`tools\find-board-mac.ps1` 加 `-Class USB` / `-Class USBDevice` 来源；`list-ports.ps1`、`check-com-port.ps1` 改为复用共享实现 | 真机（5 块板）：8 个串口全部识别（COM5/7/8/9/10 = Espressif，COM3/4/6 = CH340）；5 个 MAC 全部认出；桩件 8 组 24 条断言全过；12 条退出码全部符合预期 |
| 顺带 | 修掉 P2-3 埋的编码雷：`edit` 工具落盘的 `.ps1` **丢了 UTF-8 BOM** → PS 5.1 按 GBK 解中文 → 整份文件解析崩 | `tools\find-com-port.ps1`、`deploy\export-local.ps1` 已补回 BOM；门 `tools\ps1-bom-check.ps1` → fine 63 / missing BOM 0 |
| 顺带 | `check-com-port.ps1` §4 照出一个此前没人看到的真故障 | 一台 `Unknown USB Device (Device Descriptor Request Failed)`（`CM_PROB_FAILED_POST_START`，实例 `USB\VID_0000&PID_0002\...`，status=Error）+ 3 个 Intel IPF Provider `Degraded`；**与板子无关**，是主机侧设备 |
| 顺带 | 同根因扫描（`grep` 4 个 API × 全部 `.ps1`，43 命中） | 除已修的 4 个文件外只剩 `_tmp\find-com-port.stub-*.ps1` 两份**过时的旧桩件副本**（草稿区，未改）；`tools\free-serial-port.ps1`、`serial-monitor.ps1` 不含这些 API → **没有仍瞎的活消费者** |
| P1-1 | 新建 `docs\真源索引.md`（每个真源的「谁在读 + 已知坑」）+ `tools\check-docs-consistency.ps1`（两份 `.env` 一致性 / 本文件数字对 `seed_agents.sql` 头注 / 汇总 BOM 门 / 真源索引里的路径存在性） | checker 实测 PASS 3 / FAIL 1 / SKIP 3；唯一 FAIL = `seed_agents.sql` 头注写 135 而本文件写 150（**真滞后**，批次 2 重导修）——这条 FAIL 就是 checker 的价值 |
| P1-2 | `tools\touch-profiles.txt` 表头 11 列 → 13 列（补 `led` / `sleep`）；`tools\check-profiles.ps1` 加**第 8 项**：把固件 `esp-spot\example\xiaozhi_wakeword_up\main\boards\esp-spot\config.h` 的 `DOLL_PAD_TABLE` 折出的四列与真源表逐档比对 | 表头只改第 159 行（19050→19060 B，174 行不变，逐行 SHA256 只此一行不同）；第 8 项实测 **11 档全 OK**；整脚本 `119 OK / 0 FAIL / 11 skip`，exit 0（11 skip = 第 7 项 `build-<tag>\xiaozhi.bin` 未编译，源码级已证） |
| P1-3 | 结果模板补「音乐(IO7)」列；21 套时代旧结果改名 `legacy-` | 见 §5；`doll-test-21.ps1` 20,998→21,233 B，11 列对齐，parseErrors 0 |
| 顺带 | 直连本机 MySQL 复核 §1 现役数字（只读 SELECT） | `ai_agent=150`、`ai_tts_voice=305`、`ai_device=5`；5 台设备绑定逐一核对（`64:4c`→`ag_bear_zh`、`65:38`→`ag_skeleton_r31_zh`，与 §2 判定一致）→ 反证 `seed_agents.sql` 头注的 135 是导出滞后 |
| P1-4 | 固件小残留 4 条：① Kconfig `ESP_SPOT_SHAKE_THRESHOLD_MG` 的 help 说"本板不在 MOTION_EVT_SHAKE 上唤醒"（**2026-10-03 起已算唤醒**，`push.cc:1044` 的 "S"）② `simple_touch\main\main.c` 头注释只列 5 列、漏了 0.050/v1b 且 L2~L5 标签错位（还把 `tools	ouch-levels.txt` 写成了真 TAB）③ `esp_spot_touch_filter.cc:76-77` 的 `%lld` 打空 ④ `config.h` 的守门宏与调用挤在同一物理行 | ①② **已改并提交 `b4afabb`**（`git diff --numstat` = 10/10 + 4/3，`main.c` 行数仍 287、两份文件 `hasBom` 均保持 False、`git status` 只有这 2 个文件）；③④ **缓改**：会动 `app` 分区 md5 / `__LINE__`，必须先重建 + 重新基线（见 §7.9） |

### 4.2 2026-10-06 第四批（批次 2 · 部署产物 / 期望值跟着产物走）

| 项 | 动作 | 结果 |
| --- | --- | --- |
| P0-2a | 重跑 `deploy\export-local.ps1`（`deploy\out\` 从 09-26 旧快照换成现役） | `db.sql` 331,587 → **1,142,624 B**（150 智能体）、`patches\voice_fx.json` 1,753 B/10 条 → **25,833 B / 135 条配方**、`patches\REDACTED.py` 2,923 → **11,595 B**（补回原生 pitch/回声/退避）、新增 `patches\aitoy_tts_fx.py` 4,999 B、`out\.env` 941 B、`docker-compose.full.yml` 4,644 B、总 **58.6 MB**；`export_exit=0` |
| P0-2b | `xiaozhi-server\make-seed-sql.ps1` 头注/自检里写死的 135 → **从库里现查**（新增 live-count 块 + 截断 WARN）；重导 `seed_agents.sql` | 735,619 → **805,663 B**，头注 = `150 智能体 + 305 音色 + 5 设备绑定`；旧文件自动备份 `seed_agents.backup-20261006-1100.sql`；`seed_exit=0` |
| P0-2c | 部署自检不再写死数字：`export-local.ps1` 导出时写 `out\expected.txt`（`AI_AGENT` / `AI_TTS_VOICE` / `AI_DEVICE`），`first-deploy.ps1` 第 5 步读它并与云端实际行数逐个比、不等即 throw | 删掉 `if ($agents -ne "21")` 硬断言；`out\expected.txt` = `AI_AGENT=150` / `AI_TTS_VOICE=305` / `AI_DEVICE=5`；两文件 `parseErrors=0`、`.ps1` BOM 保留 |
| 顺带 | 同根因扫描（**读文件的编码坑**）：`Get-Content` 读无 BOM 的 UTF-8 中文文件会按 GBK 解、**还会吃掉换行** → 行数少算（实测 `deploy\.env` 3 条报成 2 条） | 已修 `deploy\export-local.ps1`（`.env` 计数）、`deploy\first-deploy.ps1`（`expected.txt` 读取）改 `ReadAllText` + UTF8；48 个自有 `.ps1` 全扫：其余 `Get-Content` 命中都是日志/状态文件（非 CJK），14 处 CJK 写出（`Export-Csv` / `WriteAllText`）已显式 `-Encoding UTF8` → 无需改 |
| 顺带 | `tools\check-docs-consistency.ps1` 复跑 | `PASS 3 / FAIL 1` → **`PASS 4 / FAIL 0 / SKIP 3`，exit 0**（那条 FAIL 已被 P0-2b 修掉） |

### 4.3 2026-10-06 第五批（批次 3 · 减重）

| 项 | 动作 | 结果 |
| --- | --- | --- |
| 删 | 纯构建产物（构建命令可重新生成）：`app\flutter_app\build` 3,097.1 MB / 6,486 文件；`esp-spot\example\espnow_ctrl_demo\gesture_ctrl_led_strip\{led_strip_receiver,rotate_ctrl,tap_ctrl}\build` 159.4 / 161.1 / 144.9 MB；`esp-spot\example\simple_touch\build` 135.2 MB | 合计 **3,697.6 MB**；删前逐个断言 `Resolve-Path` 落在 `C:\AITOY\` 下、且叶子名恰为 `build` |
| 搬（可逆） | `_tmp\flutter_setup` 2,092.6 MB（大件 = `flutter_windows_3.47.5-stable.zip` 1,843.9 MB + `cmdline-tools.zip` 147.8 MB + 73.5 MB 日志；**真 SDK 在 `C:\flutter`**，这份只是安装包/备份）；`_tmp\sieve\temp` 36.3 MB（1,441 mp3 派生物；`筛选工程_交接\试听` 已落地 90 mp3，再生脚本 `_tmp\sieve\gen-sieve-csv.ps1` / `gen-sku-audition.ps1` / `tools\make-slot-audition.ps1` 全在位）；全部 **39 个 `.mimosa`** 278.2 MB（mimosa 插件的改动基线，读不懂就先搬别删） | 合计 **2,407.1 MB** → `C:\AITOY-quarantine-20261006\`（`.mimosa` 扁平命名 `mimosa__<相对路径，\ 换 __>`）；搬前断言源在 `C:\AITOY\` 下、目标不存在 |
| 结果 | `C:\AITOY` **8,780.4 MB → 2,675.6 MB**（42,861 文件），净减 **6,104.8 MB ≈ 5.96 GB**；隔离区 2,407.1 MB / 13,470 文件（其中 2,065.6 MB 的 Flutter/Android 安装包与大日志已于当日按用户确认删除，现存 **341.6 MB / 13,422 文件**，明细见隔离区 `README.txt`） | 复验：22 个关键路径全部在位；`esp-spot` 的 `git status --porcelain` = 0 行、HEAD `b4afabb`（`.mimosa` 均为未跟踪物，搬走后归零）；`tools\check-docs-consistency.ps1` = **PASS 4 / FAIL 0 / SKIP 3，exit 0**；`tools\check-profiles.ps1` = **exit 0** |
| 顺带 | 枚举坑：`Get-ChildItem -Directory -Recurse -Filter '.mimosa'` 递归返回 **0**，而 `-Include '.mimosa'` 与 `Where-Object Name -eq '.mimosa'` 都返回 **39** → 批量操作前先打印 `found = N` 核对，别只信一种枚举写法 | 第一遍搬 0 份、第二遍搬 39 份；无破坏 |

> 恢复：`Move-Item C:\AITOY-quarantine-20261006\<名> <原路径>`（`.mimosa` 按扁平名反解）；确认无用后可整体删除隔离区。
### 4.4 2026-10-06 第六批（App 线收口 · 未提交改动入库并推私有库）

| 项 | 动作 | 证据 |
| --- | --- | --- |
| 收口 | 机器狗遥控那批改动（`remote_page.dart` +658 / `robot_dog_service.dart` +741 / 三语 i18n / 狗产品数据 26→28 / 两张狗图 / 新增 `robot_dog_service_test.dart`）本来在工作区搁置约一天（18 改 + 3 新增） | 提交 `48209df`（21 文件，+2490 −246）+ `1e54832`（`README.md` / `pubspec.yaml`） |
| 验证 | 收口前先跑全量测试，通过才提交 | `flutter test` → `All tests passed!`（**+151**，exit 0）；`git status --porcelain` = 0 行 |
| 推送 | 推用户自有私有库（`origin` = `github.com/izzyHuCN/xingyou_app`，与 `esp-spot` 的上游 Gitee 仓库无关，**那个绝不能推**） | `git push origin master`：`30cf93a..1e54832`，exit 0；`@{u}...HEAD` = `0 0`；`origin/master` = `1e54832` |
| 文档 | `app\flutter_app\README.md` 状态块不再是「M0 骨架、没有业务」；§4 页面表补齐 11 页；§6 骨架期取舍订正（`ble_service` 已接插件、`main.dart` providers 已注册）；`app\README.md`（交接包）订正工具链现状 + 三条红线复核；`app\进度与交接_App侧.md` 加收口记录 | 三份文档均 LF / 无 BOM；`README.md` 15,748 B |

**仍未做**：机器狗遥控真机联调（协议对齐 `ToyDogUnified` 固件文档，未见真机）；iOS 出包需 Mac；上架三件套（图标/启动图美术稿、法务文本定稿、生成式 AI 备案）。

### 4.5 2026-10-06 第七批（GitHub 私有仓库备份 · 首次入库）

| 项 | 动作 | 证据 |
| --- | --- | --- |
| 建仓 | `gh` CLI 已用 keyring 登录 izzyHuCN（token scope 含 repo），**不需要浏览器、也不需要过 2FA** 即可建库与推送 | 私有库 `izzyHuCN/AITOY`，默认分支 `main` |
| 入库 | 4,177 文件 / 266 MB：根文档与 CSV、`docs`、`tools`、`doll-voice`（语音源 + 29 张审计 CSV）、`doll-product`、`筛选工程_交接`、`deploy`、`xiaozhi-server`（不含数据卷/种子 SQL）、App 文档与机器狗工程、`_dist` 交付 APK、`BGM素材`、`christmas-assets`、`_tmp` 草稿、`_archive`（含 bundle 与 patch 两个快照） | 首次提交 `d546cfa`；`git ls-remote origin HEAD` 与本地 HEAD 逐字一致 |
| 不入库 | vendor（`esp-idf-5.5` / `esp-spot` / `app/flutter_app`，各自上游或独立仓库）、构建产物、以及全部密钥：`.env`、`deploy\keys\`、`*.jks`/`key.properties`、`seed_agents*.sql`、`.config.yaml*`（含 `.bak-*`/`.local-mode`/`.api-mode` 变体）、`xiaozhi-server\mysql\|redis\|uploadfile`、`deploy\out\`、`_backup_before_volc.sql.gz` | `.gitignore`（1.0 KB）+ `.gitattributes`（`* -text`，禁止 EOL 转换 → 保住 `.ps1` 的 BOM+LF 与 `.bat` 的 GBK+CRLF 原字节） |
| 脱敏 | 交接文档 §3.1 密钥表（9 行，火山/DeepSeek/百炼/智控台/MySQL/Redis/GLM/SSH）与 4 份历史文档里的 API Key 改成指针 | 全仓复扫 `sk-*`/`AKLT*` 命中 0；明文集中到 `C:\Users\26922\.aitoy-secrets\项目密钥清单.md` |
| 残余（已知） | ① MySQL/Redis 口令是 31 个脚本与文档里的本地约定值（`deploy\.env` 为真源），未逐个改写 —— 改一处会破坏一排工具 ② 机器狗工程里场地 WiFi/OTA/Telnet 口令按原样入库（运行期配置，改源码会影响构建） | 需要收敛时单开一批，不在本次范围内 |
### 4.6 2026-10-06 第八批（资源包全线重建 + 上游编码 bug）

| 项 | 动作 | 证据 |
| --- | --- | --- |
| 定位 | 菜单第 1 项"不管选什么都报 `[失败] 资源包还没打`"的根因 = **`C:\AITOY\doll-voice\packs\` 目录不存在**，所以任意 `角色-语言` 都被 `tools\loadtest\prep-group.ps1:158-164` 的预检拦下 | `Test-Path` = MISSING；`docs\STATUS.md:131` 其实**早就记过这件事**（批次 1 归到"文档滞后"，没当故障处理 —— 我的漏判） |
| 溯源 | 删除动作来自 2026-10-05 那轮清理：`_tmp\cleanup_aitoy.py:40` 把 packs 定义成 `PACKS`、`:103-106` 登记成 `bins`、`:141-144` `p.glob("*.bin") → unlink()` 整批删 150 个；随后 `_tmp\cleanup2.py:120-122` 删掉留下的空目录 | 10-02 基线 `_tmp\_baseline_manifest.json`（mtime 2026-10-02 15:10）里 150 个 `doll-voice/packs/*.bin` 全在（例 `santa-zh-assets.bin` = 3,173,221 B）；`cleanup_aitoy.py:3` 显式保护了 `app`，packs 没拿到同等保护 |
| 重建 | `doll-voice\build-pack.ps1` 就地重打（**离线，不调火山 TTS**：每角色 `ogg\` 16 段 + `bgm\bgm_1..3.ogg` + `voices.json` 全在位），实测 **3.9 秒/包**；`build-all-packs.ps1` 全量跑完 **150/150 OK，exit 0，454.73 MB**，并写出 `doll-voice\_packs-summary.csv` | 上游依赖全在位：`esp-spot\example\xiaozhi_wakeword_up\scripts\build_default_assets.py`、`managed_components\espressif__esp-sr\model`、`managed_components\78__xiaozhi-fonts`、`C:\Espressif\python_env\idf5.5_py3.11_env\Scripts\python.exe` |
| 上游 bug ①读 | `build_default_assets.py` 4 处 `io.open(sdkconfig_path, "r")`（无 encoding）→ 中文 Windows 按 GBK 解 UTF-8 → `UnicodeDecodeError: 'gbk' codec can't decode byte 0xad`，**只有显示名恰好含非法 GBK 字节对的 `-zh` 槽位**（child/duck/pumpkin_monster/snowman/tree/skeleton/gnome_r10…共 14 个）失败 | 修法：新增 `_read_sdkconfig_text()`（UTF-8 → GBK → `utf-8,replace`，并把 CRLF/CR 归一成 LF 保持文本模式原语义），4 处改成 `io.StringIO(_read_sdkconfig_text(...))` |
| 上游 bug ②打印 | `print(wake_word / display)` 在 `ñ`(U+00F1) 上 `UnicodeEncodeError: 'gbk' codec can't encode character '\xf1'`，而且发生在**包已生成之后** → 调用方把好包报成失败；`-zh` 修好后失败集合整体搬到 `-es`（8 个） | 修法：模块级 `sys.stdout.reconfigure(errors="replace")` / `stderr` 同款；顺带把 `open(config_path,'r')` 读 `generate_config_json()` 写的 UTF-8 也显式指定 `encoding='utf-8'` |
| 并发坑 | 上游把中间产物写死在**固定** `%TEMP%\temp_build`（非 per-slot）→ 两个槽位同时打会互踩，表现为随机 `assets build failed`（单独重跑就好，`skeleton_r31-zh` 就是这么假失败的） | 修法：`doll-voice\build-pack.ps1` 给本槽位专属 `%TEMP%\dollpack-tmp-<role>-<lang>` 并在 `finally` 里还原；验收 = 两个槽位并发跑都 exit 0（BOM 已按铁律 8 补回、`parseErrors=0`） |
| 内容门 | 新增 `doll-voice\verify-pack-contents.py`：逐包解容器 → `index.json` 严格 UTF-8 → 唤醒词/显示名逐字对 `voices.json`、语言 `cn`/`en`、21 文件 / 19 片段、每段 `OggS`、`srmodels.bin` 在位 | 跑出来 **150/150 content verified，ALL OK，exit 0**；`doll-voice\show-pack.py` 0 问题行 |
| 反例（不验证就会漏） | 首轮我**在打补丁前**跑的包里有 136 个 `index.json` 显示名是**乱码**（`santa-zh` 实测 18 字节，正确「圣诞老人」12 字节）—— 尺寸/存在性检查完全看不出来；与 10-02 基线"36 个多 6 字节"正是 18−12 | 修好后重打：**135 个与 10-02 基线逐字节同尺寸、0 个不同**，其余 15 个是 10-05 新增的 5 款产品（`skeleton_r31/r32`、`bear_r33`、`dachshund_r34`、`broom_r35`，各 3 语），基线里本来就没有 |
| 上游 bug ③**固件构建** | **ESP-IDF 自己的 `idf.py` 把子进程输出按 UTF-8 解码、再往 GBK 控制台写**，而项目脚本按系统 locale（GBK）打印 → 中文字节被解成 U+02A5 之类字符、写不回去 → `idf_py_actions\tools.py:438 output_b.decode(errors='ignore')` + `:501 output_converter.write(output)` 抛 `UnicodeEncodeError: 'gbk' codec can't encode character '\u02a5'` → asyncio 转发线程死掉 → `RuntimeError: Event loop is closed` → `[ERROR] build failed`。**受影响面 = 所有"资源步骤要重跑"的固件变体**（首次构建 / 改过 sdkconfig / 删过 `generated_assets.bin`：`console-en`、`console-cn`、11 个产品档），**不是某一个人设**——这就是"其他人设是否也一样"的答案 | 复现：`Remove-Item esp-spot\example\xiaozhi_wakeword_up\build-console-en\generated_assets.bin` 再跑 `build-console.bat en`，traceback 与用户 13:35 的失败逐字相同；字节级探针实测同一段 `b'custom wake word: sheng dan lao ren (\xca\xa5\xb5\xae\xc0\xcf\xc8\xcb)'`：按 UTF-8 解 = U+02A5（idf.py 的做法）、按 GBK 解 = 「圣诞老人」（脚本实际编码）。修法：`build_default_assets.py` 的 stdout/stderr 改成 `reconfigure(encoding="utf-8", errors="replace")`（与 idf.py 的假设一致）→ 再删 bin 重编 = **`Project build complete.`、exit 0** |
| 入库 | 上游修复提交进 `esp-spot` 分支 `aitoy/doll-productization`：`9e2a44a`（+47/−6，读/写/打印三处编码）、**`057afe9`**（+20/−7，stdout/stderr 显式 UTF-8）；两处都**未推**（`origin` 是上游 Gitee） | `git log --oneline -3` = `057afe9` / `9e2a44a` / `b4afabb` |

> 结论（可复用）：**"包在、包非空、包尺寸对"不等于"包内容对"**；重建资源包后一律跑 `doll-voice\verify-pack-contents.py`，它比对的是语义字段（唤醒词/显示名/语言），不是字节数。

### 4.7 2026-10-06 第九批（prep-group 两处"假失败" + 子进程编码 + 英文产品档固件）

| 项 | 动作 | 证据 |
| --- | --- | --- |
| 烧后实测窗口太短 | `tools\loadtest\prep-group.ps1` 的 `Get-PrepBootLog` 加 `[int]$Duration = 25`；烧完固件那次实测确认改用 `-Duration 45` | 烧后首启要先做 OTA/激活：`_serial-prep-verify-20261006-142034.log` 停在第 19,450 ms 的 `HttpClient: Established new connection`，唤醒相关行（`MODEL_LOADER` / `CustomWakeWord`）还没出现 → 误判"测不到"、不写 `.flashed-firmware.txt`（下次会白重刷一遍固件） |
| 烧包判定认中文 → 假失败 | `flash-assets.bat` 在中文 OK 行后加 ASCII 哨兵 `echo [OK] PACK_FLASHED %ROLE%/%LANG%`；`prep-group.ps1` 的判定改成 `\[OK\]\s*(资源包已写入\|PACK_FLASHED)` | 桩件实测（无控制台的后台作业）：同一句 `[OK] 资源包已写入` 在 `$pkLines` 里变成乱码、中文正则 **False**；换 ASCII 哨兵后 **True**。原来明明烧成功还报 `[失败] 资源包烧录没成功（exit 0）` |
| 子进程输出编码 | `prep-group.ps1` 开头 `try { [Console]::OutputEncoding = [Text.Encoding]::GetEncoding(936) } catch { }` | 后台作业没有控制台时该值不是 936，`build-console.bat` 的中文进度会显示成乱码（判定用 ASCII 关键字，不受影响） |
| **英文产品档固件** | `build-test-profile.bat` 加第 4 个参数 = 语言（`zh` 缺省 / `en` / `es` 按 en 编）：`en` → `sdkconfig.console-en-<tag>` + `build-en-<tag>`，只把 4 个 SR 语言键换成 EN multinet；`prep-group.ps1` 的产品档判定从"仅 console-cn"放开到"所有 console 线"，英文档 `$need = profile-en-<tag>`、构建命令追加语言参数、BGM 预检认 `build-en-<tag>` | 起因：用户 2026-10-06 报"四个触摸点语音与体验卡不一样" —— `bear_r33` 英文包只能配通用 `console-en` 固件 → 四触点退回生产映射（`IO3=nose / IO9=hat / IO13=belly / IO14=neck`）⇒ 肚子摸出 `nose_1`、手摸出 `belly_1..4`、脚摸出 `neck_1`。`tools\touch-profiles.txt` 头注本来就把 `lang` 定义成 zh/en/es，只是 11 行全是 zh |
| 顺带教训 | 管道被截断后不要信 `$LASTEXITCODE` | `check-com-port.ps1` 因 `\| Select-Object -First 26` 截断而报 exit 1/-1；同一命令 `> $null` 完整跑 = 0 |

### 4.8 2026-10-07 玩偶线改造 B0~B8（按 `docs\计划_2026-10-07_玩偶线改造方案.md` 执行）

| 批次 | 动作 | 证据 |
| --- | --- | --- |
| B0 | 冻结基线：根目录 32 个串口日志移入 `_tmp\logs\20261006-root\`、危险清理脚本移入 `_archive\危险脚本_勿运行\`、`.gitignore` 忽略 `_tmp/`；BGM 长按口径统一 1000ms | 提交 `42c8a0b` / `f2ca382`；四门禁全绿 |
| B1 | 只读产出：《灵敏度总表 150 套》+ 音色台账 + 空闲音色清单 | `docs\灵敏度总表_20261007.csv`；提交 `85734bd` |
| B2 | 板子自动识别 + 一键烧录 | `tools\board-registry.csv` + `tools\auto-flash.ps1` + 菜单第 17 项；实测 `bear_r33/en` 四步全过；提交 `dbdce91`。2026-10-07 现场再次验：COM8 / `d0:cf:13:31:65:38` / rabbit_r26·zh / 非受保护 ⇒ `-DryRun` 6 步全过 |
| B3 | 唤醒链路大改：叫名字 → 云端直接接话；摇晃/BOOT 只播本地唤醒词；`audio_service.cc` 本地 clip 播放期不喂唤醒检测 | esp-spot 提交 `ea46a6c`；服务端 4 个补丁（`xiaozhi-server\patches\README.md` 有全表 + md5 + 回滚）；库 4 项（302=20 / 105 / 311 / VAD 0.4+400）；150 包按 0.18 重打 → `check-wake-words.py` + `verify-pack-contents.py` 双绿；父仓提交 `00658ff` |
| B4 | 打断优先级仲裁：云端 > 触摸 > BGM（云端会话期触摸/BGM 一律抑制，只记日志不抢话） | `doll_voice.h/.cc` 的 `PlaySource` + `IsCloudSessionActive/CurrentSource/StopLocalAudio`；验收脚本 `tools\test-priority.ps1` + 菜单第 18 项；bin 里 3 处 `suppressed: cloud session active`、旧抢占日志 0 处 |
| B5 | 灵敏度统一：四触点 0.050/sens9/filter-on/3、**BGM 点独立 0.080**（`DOLL_BGM_TOUCH_THRESHOLD` + static_assert + 可 grep 的字面量）、唤醒 0.180、上行麦克风 **36 dB**、通用档模板六键补平；新增门禁 `tools\check-sensitivity.ps1`（七段）+ 菜单第 19 项；全档固件强制重编（en 12/12 ✅、zh 进行中） | esp-spot 提交 `eeae1b9` + 父仓 `738f6f2`；门禁首跑 `PASS 14 / FAIL 4 / SKIP 1`，4 条 FAIL 全是"旧 bin 缺新字面量" |
| B7 | 皇家卫兵三语「憨憨笨笨」音色：Round 11 试听包 18 候选 → 用户点号（zh 最后一个 / en 倒数第二个 / es 第三个）→ `voices.json` 三行改为 `saturn_zh_male_tiancaitongzhuo_tob` -6/1.00 ・ `ICL_uranus_en_male_noah_tob` -6/0.96 ・ `en_male_fernando-martinez_uranus_bigtts` -8/0.94 | 试听包 `音色试听15_第11轮_bear33_三语憨憨_20261007\`；重录 3 套 + 重打 3 包（3.09/3.24/3.20 MB）+ `verify-pack-contents.py` 150/150 ALL OK + 云端 `apply-voice-matrix.ps1` 同步 3 个智能体；提交 `8bc146a` |
| 口径变更 | 历史误配：`sys_params 105` 曾设500，但实际是每日累计额度；2026-10-08已纠正为0，单次500由回复限流器实施 | 改前真值 `xiaozhi-server\b3-db-before-20261007-160518.json`；提示词补丁新 md5 `2a792cd3fa5dd1547c60bf364e8c21fd`（容器内一致） |
| B8 | 菜单：第 17/18/19 项 + 口径 135/45 → 150/50（只改活界面）；第 8/14 项从"指向不存在的脚本"改成真实命令；`135套验收清单.md` 归档 `_archive\老文档\`；4 个修复脚本沉淀进 `tools\aitoy-*.py` | 提交 `1dcb031` / `d828e23` / `7be027e`；`check-docs-consistency` 回到 `PASS 4 / FAIL 0 / SKIP 3` |
| 顺带修的 bug | `doll-voice\regen-all-volc.ps1` 的片段数门槛写死 10（现役 16）⇒ 把所有成功的重录误判 FAIL；菜单入口指向不存在的 `start-server.bat` / `run-test.bat` | 改成 16 后重录 3 套全 OK；菜单改调 `docker compose` / `flash-idf55.bat`+`monitor-idf55.bat` |
| 顺带教训 | 用 `write` 工具写 `.ps1` **必丢 UTF-8 BOM**，PS 5.1 会把中文按 GBK 解 ⇒ 整份脚本语法崩（`[澶辫触]` 那种乱码）；`.bat` 同理必须按 GBK 写回 | 本轮又踩两次：`_tmp\flash-when-ready-rabbit.ps1`（11 条语法错）与 `ESP-Spot测试菜单.bat`（写成 UTF-8 后 72908 → 84593 字节）—— 都已按铁律 8 修正 |

## 5. 已知文档滞后（批次 1 用脚本统一治理）

| 文档 | 写的 | 实际 |
| --- | --- | --- |
| `135套验收清单.md` | 文件名 135 | 正文 **150 套**（50 角色） |
| `ESP-Spot玩偶_交接文档_20260926.md` | 45 角色 / 135 套 | 150 套；作者自己标注落后 |
| `doll-voice\README.md`、`doll-product\*`、`筛选工程_交接\*` | 45 / 135 | 150 套；`doll-voice\README.md` 承诺的 `packs\` 目录 2026-10-05 被清理轮误删，**本日已全量重打**（150 个 / 454.73 MB，见 §4.6） |
| `xiaozhi-server\seed_agents.sql` 头注、`deploy\README.md` | 135 / 242 音色 / 21 智能体 | **150 智能体 / 305 音色**（2026-10-06 直连本机 MySQL 实测 `ai_agent=150`、`ai_tts_voice=305`、`ai_device=5`）；`seed_agents.sql` 头注**已修**（批次 2：脚本改成从库里现查，重导后 805,663 B / 头注 150 智能体 + 305 音色 + 5 设备绑定） |
| `deploy\out\db.sql` | 21 智能体快照（09-26） | **已重跑**（批次 2，`export-local.ps1`）：1,142,624 B / 150 智能体；同目录 `voice_fx.json` 补到 135 条配方 |
| `tools\touch-profiles.txt` 表头 | 11 列（本条已过时） | **已补成 13 列**（P1-2，2026-10-06）：11 个数据行里 10 行 13 段、`cookie_r25_bgm` 10 段（尾部走缺省） |
| `筛选工程_交接\00~06`（09-29 写） | "hand_/foot_/head_ 6 条固件永远不播"、"只有生产/测试两套写死映射"、固件行号 `esp_spot_board_push.cc:488/511/522/599-607` | **前提已被产品化覆盖 + 行号全失效**：现在按 `config.h:385` 的 `DOLL_PAD_TABLE`（4 个 `ESP_SPOT_PAD_IOxx_FUNC` 选功能）注册、`esp_spot_board_push.cc:561` 按表播；现有 11 行产品档里 `hand`/`foot`/`head` 都在用 → 死音频变成**按档算**（典型 4 条）；复核与最短路径见 `筛选工程_交接\07_复核_20261006_现状差量.md` |
| `test-results-20260922/23.csv` | 21 套时代 | 已改名 `legacy-test-results-2026*.csv`（同目录）；`doll-test-21.ps1` 已补「音乐(IO7)」列；旧名只被 `_tmp\_baseline_manifest.json`（历史快照，无脚本读）引用 |

## 6. 未完成事项

| 批次 | 内容 | 状态 |
| --- | --- | --- |
| 0 | 安全收敛 + esp-spot 入库 + 本文件 | ✅ 完成 |
| 1 | P0-1 ✅ · P1-1 ✅ · P1-2 ✅（表头 13 列 + 第 8 项，119 OK / 0 FAIL / 11 skip，exit 0）· P1-3 ✅（音乐列 + legacy 改名）· P1-4 ✅（2 条 doc 级已改并提交 `b4afabb`；2 条改字节的**按纪律缓改**，见 §7.9） | ✅ 完成 |
| 2 | 上云三处断点（`first-deploy.ps1` 硬断言 `ai_agent=="21"`、`out\` 09-26 旧快照、seed SQL 头注写死 135）—— **三处全修**：硬断言改成读 `out\expected.txt` 逐个比、`out\` 重跑、seed 头注改成现查库 · 筛选工程分母写死（记档搁置：收益仅 ~87 KB / 3.03 MB ≈ 2.8%） | ✅ 完成（P0-4 筛选工程**已落档搁置**：复核 `筛选工程_交接\07_复核_20261006_现状差量.md` —— 方案仍成立，但「6 条永不播」的前提已被产品化覆盖，收益 ≈2.8% 不足以单独开工） |
| 3 | 减重：`app\flutter_app\build` 3.1 GB、esp-spot 4 个 build 615 MB、`.mimosa`、`_tmp\sieve\temp`；`_tmp\flutter_setup` 2 GB **只搬不删** | ✅ 完成：删构建产物 3,697.6 MB + 搬走 2,407.1 MB（隔离区 `C:\AITOY-quarantine-20261006`）→ 工作区 8,780.4 → 2,675.6 MB；验收 = 22 个关键路径在位 + esp-spot git 干净 + 两个 checker exit 0（见 §4.3） |
| App | App 线收口：未提交改动入库 + 文档同步 + 推私有库（`48209df` / `1e54832`，`flutter test` 151/151） | ✅ 完成 2026-10-06（见 §4.4） |
| 5 | 资源包全线重建（`doll-voice\packs\` 被 10-05 清理轮误删）+ 修上游 `build_default_assets.py` 的读写打印三处编码 bug（`esp-spot` `9e2a44a`）+ 新增 `doll-voice\verify-pack-contents.py` 内容门 | ✅ 完成 2026-10-06（见 §4.6） |
| 4 | 上云（Phase 0~5） | 等正式板到货 |
| GitHub | GitHub 私有仓库备份（私有库 izzyHuCN/AITOY，首次入库 d546cfa，4,177 文件 / 266 MB） | ✅ 完成 2026-10-06（见 §4.5） |

## 7. 铁律（碰了就是事故）

1. **永不 `docker compose down -v`** —— 会删 MySQL 卷。
2. **烧完固件必须重烧资源包** —— 否则 `assets` 分区被写回默认包（日志会显示 `voice pack: 10/16`）。
3. **esp-spot 别跑 `git checkout .` / `git clean -fd`** —— 产品化改动已入分支，但仍别对着工作区乱清。
4. 别 `erase-flash`（清 NVS）；别手改 `.flashed-firmware.txt` / `.flashed-profile.txt`。
5. 智控台网页里保存「自定义 OTA 地址」= **永久覆盖 NVS**。
6. 不把 3306 / 6379 / 8000 / 8002 / 8003 里除 8000/8002/8003 之外的端口暴露公网。
7. `_tmp\docgen`、`_tmp\render` 的产物是派生物，删前确认交付件已落地。
8. **写 `.ps1` 必须 UTF-8 带 BOM + LF**（PS 5.1 读无 BOM 的中文 `.ps1` 会解析崩）；门 = `tools\ps1-bom-check.ps1`。`edit` / `write` 工具落盘会**丢 BOM**，落盘后必须补回 EF BB BF。
9. **改动产线固件源码前先想"会不会动 app 分区的 md5"**：`_tmp\_final_verify.py` 用 md5 证明四个灵敏度变体零影响、`_tmp\_baseline_manifest.json` 是编辑前基线；`esp_spot_touch_filter.cc` 的日志格式、`config.h` 的物理行布局都被**故意**保持逐字节稳定，改它们必须先重建 + 重新基线，否则证明链断。

10. **`build` 产物和 `.mimosa` 不进工作区**：构建产物随用随删（删前确认交付件已落地，见 §7.7）；`.mimosa` 是 mimosa 插件的改动基线，会自动重建，别提交。批次 3 搬走的 2.41 GB 在 `C:\AITOY-quarantine-20261006`；其中 **2,065.6 MB 的 Flutter/Android 安装包与大日志已按用户确认删除（现存 341.6 MB）**——真 Flutter SDK 在 `C:\flutter`，删的只是安装包备份；剩下 `flutter_setup\shots\`（App 截图，`app\进度与交接_App侧.md` 引用过）、`temp\`（1,441 条 mp3）、39 个 `.mimosa` 仍在，确认无用后可整体删。
11. **四个 git 仓库各有本地改动，别对着工作区乱清**：`esp-spot` 的产品化改动已入分支 `aitoy/doll-productization`（tip `9e2a44a` = 本日修 `scripts\build_default_assets.py` 三处编码 bug；此前 `b4afabb`。**未推**——`origin` 是上游 Gitee `esp-friends/esp-spot`，绝不能推；快照在 `_archive\esp-spot_doll-productization-20261006.bundle`）；`app\flutter_app` 已入库并推自有私有库（`1e54832`，2026-10-06）；`esp-idf-5.5` 的 FreeRTOS `xTaskCreateRestrictedPinnedToCore` 等本机改动物**只在工作区**，快照 `_archive\esp-idf-5.5-local-patch-20261006.patch`（4,076 B，reverse-apply 校验通过）。
12. **密钥只住在 `C:\Users\26922\.aitoy-secrets\`**（ACL 仅当前用户）：`项目密钥清单.md`（火山单 Key / DeepSeek / 百炼 / 智控台 secret / MySQL·Redis / SSH 说明）、`android-keystore-password.txt`、`C:\Users\26922\.aitoy-secrets\_archive\seed_agents.backup-20260926.sql`。仓库里所有密钥位置只留指针，**不要把该目录内容提交回仓库**；根目录本身也是 git 仓库（origin = github.com/izzyHuCN/AITOY，私有），所以别在根目录跑 `git checkout .` / `git clean -fd`。
13. **`doll-voice\packs\` 是可再生的，但绝不是垃圾**：它由 `doll-voice\build-pack.ps1`（离线、3.9 秒/包）从 `doll-voice\<角色>\{zh,en,es}\ogg\` + `<角色>\bgm\` + `voices.json` 重新打出。删除/搬迁前**必须问**——2026-10-05 的清理轮把它当"派生物"整批删了 150 个，直接让菜单第 1 项全线报错（见 §4.6）。
14. **重打资源包后必须跑 `doll-voice\verify-pack-contents.py`**：它逐包比对 `index.json` 的唤醒词/显示名/语言 + 21 文件 / 19 片段 / `OggS` / `srmodels.bin` 与 `voices.json`。**尺寸对不等于内容对**（首轮 136 个包尺寸正常、显示名是乱码，只有这个门能抓出来）。
15. **别在重打期间手跑打包脚本**：上游 `build_default_assets.py` 的中间产物写死在固定 `%TEMP%\temp_build`，两个槽位并发会互踩成随机 `assets build failed`。`build-pack.ps1` 已给每槽位专属 TEMP，但**同一条链上不要并发**。
17. **改 sdkconfig / 换固件变体后必须强制重跑资源步骤再算"构建验证过"**：ESP-IDF 的 `idf.py` 用 UTF-8 解码子进程输出、再往 GBK 控制台写，而项目脚本历史上按系统 locale（GBK）打印 —— 中文字节会被解成 U+02A5 之类字符，`UnicodeEncodeError` 在 idf.py 内部炸掉转发线程，报成 `[ERROR] build failed`（真实原因与板子无关，见 §4.6）。因为"资源 bin 还在"就跳过这步，所以**必须** `Remove-Item C:\AITOY\esp-spot\example\xiaozhi_wakeword_up\build-<变体>\generated_assets.bin` 再编一次才算验证；正常输出里中文应显示成「圣诞老人」而不是 ʥ/. 乱码。自写脚本打印非 ASCII 一律显式 UTF-8（**读、写、打印**三处都要）。
18. **验证退出码时别截断管道**：`cmd | Select-Object -First N` 会提前终止子进程，`$LASTEXITCODE` 变成假失败（`check-com-port.ps1` 实测 exit 1/-1，完整跑是 0）。要判退出码就把输出重定向到文件或 `> $null` 再读它；判"子进程说了成功"时**优先认 ASCII 关键字**（无控制台的后台作业里 PowerShell 解码子进程中文会乱码，`[Console]::OutputEncoding` 也不是 936 —— 见 §4.7）。
19. **英文/西语包也有产品档固件了**：`build-test-profile.bat <tag> [flash [COMx]] [zh|en|es]`，英文档产物是 `sdkconfig.console-en-<tag>` + `build-en-<tag>`（只换 4 个 SR 语言键，映射/阈值/摇晃/音量/音乐点/过滤/灯/深睡一字不动）。**要按产品档验四触点，中英文都行**；只有 `official` 线路（xiaozhi.me）仍然没有产品档固件。
20. **菜单第 15 项也能选语言了**（2026-10-06）：选完产品档后多一句 `语言（回车=产品档行的 lang / en / es）`；非 zh 时 `PVFWLANG=en`（固件走 `build-en-<tag>`）并把 `_tmp\touch-profile.txt` 的 `lang=` 同步改掉（否则第 16 项会按 zh 判、与板上 en 错配）。命令行的等价入口：`build-test-profile.bat <tag> flash COMx en`。
22. **2026-10-06 用户定的三个声音参数**：① 资源包唤醒阈值 **0.180**（2026-10-07 B3/D8 由 0.22 调低，`doll-voice\build-pack.ps1` 的 `[int]$Threshold = 18`，150 个包已重打并实测一致；刻度：0.20 偏灵敏会被环境声误触发、0.30 偏钝唤不动，改完要重打全部资源包并跑 `doll-voice\verify-pack-contents.py`）；② 音乐点长按 **1000ms**（`build-test-profile.bat` 的 `BGM_HOLD_MS`；固件 `main\boards\esp-spot\config.h:655` 本来就有 1000→`"1s"` 字面量，开机日志后缀 `, bgm=hold1s`；改完要重编所有 hold 档产品固件）；③ 云端 TTS 音量 **100**（MySQL `ai_agent.tts_volume`，原全库 50，而本地触摸词被固件钉在 100；改库后清 Redis `agent:*` 缓存并重导 `seed_agents.sql`）。
23. **服务端 `core\handle\receiveAudioHandle.py` 有一份本地补丁**（`xiaozhi-server\patches\receiveAudioHandle.py`，upstream md5 `c62370dd39ce3d0e6480c953e56896dd`）：`conn.tts` 在早于 TTS 初始化的路径（`check_bind_device` 的绑定码提示音、告别语）还是 `None` 时，5 处 `conn.tts.tts_audio_queue.put(...)` 会抛 `AttributeError: 'NoneType' object has no attribute 'tts_audio_queue'`，被 asyncio 记成 "Task exception was never retrieved" ⇒ 那条会话**静默失败**（设备听不到提示音；2026-10-06 实测 50 分钟 3 次）。修法 = 换成 `_queue_tts(conn, ...)`（空值即跳过）。由 `docker-compose.yml` / `docker-compose.full.yml` 的 bind-mount 生效，**改完要 `docker compose up -d xiaozhi-esp32-server` 重建容器**；上游换镜像后 md5 变了要重取重套。
21. **产品档固件"编了没有/编对不对"不用板子就能查**：`python tools\check-profile-bins.py [产品tag]` 逐份 `build[-en]-<tag>\xiaozhi.bin` 核对真实映射行（功能 + 轮播条数）、阈值/档位号、音乐点（`bgm=IO<n>` / `bgm=none` / `, bgm=hold1s`）、触摸过滤串、灯环串、深睡串，再读 `build[-en]-<tag>\config\sdkconfig.h` 确认唤醒语言（zh = `CONFIG_SR_MN_CN_MULTINET7_QUANT 1`，en = `CONFIG_SR_MN_EN_MULTINET7_QUANT 1`）。没编过的档记 SKIP。批量编译用 `powershell -File tools\build-all-profile-fw.ps1 -Langs en,zh`（每 tag 一份 `_tmp\build-<lang>-<tag>.log`，汇总 `_tmp\build-profile-summary.csv`）。
16. **`Get-PnpDevice` 一律带 `-PresentOnly`**：不带会把以前插过的**幽灵设备**（`present=False status=Unknown`）一起列出来，把「只插一块板」误判成「插了 5 块 / 多个候选」。2026-10-06 用户现场实测推翻了我的结论（只插 `65:38` 却报 5 个 VID_303A 串口、5 个 MAC）。CIM 两个来源（`Win32_PnPEntity` / `Win32_SerialPort`）只报在场设备，不受影响。

24. **灵敏度只有一套口径，门 = `tools\check-sensitivity.ps1`**（2026-10-07 玩偶线改造 B5 落地）：四个触点 **0.050 / sens 9 / filter-on / debounce 3 / volume 100**（11 个产品档 + 两个通用档模板 `sdkconfig.console` / `-en` 全对齐）；**BGM 点（第 5 触点 IO7）单独 0.080**（`main\boards\esp-spot\config.h` 的 `DOLL_BGM_TOUCH_THRESHOLD` + `static_assert` + 开机日志 `DOLL_BGM_SENS_TAG`，`AddBgmPad()` 改用它）；唤醒词 **0.180**（`doll-voice\build-pack.ps1`，150 包实测一致）；上行麦克风 **36 dB**（`main\audio\codecs\es8311_audio_codec.cc`，旧值 30，量程 0~42）；云端 VAD `0.4 / 400ms` + `302=20 / 105=12000 / 311=true`（`xiaozhi-server\b3-apply-server-params.py` + `b3-db-before.json` 带回滚 SQL）。**动任何一个都要重跑这条门禁**：七段只读核对，`-Db off` 可离线跑、`-Strict` 把 SKIP 也算失败。
25. **菜单新增第 18/19 项**（2026-10-07）：第 18 项 = 打断优先级验收（`tools\test-priority.ps1`，4 条必过 + 1 条反向判据，抓 150 秒串口日志、按提示做 4 步手测）；第 19 项 = 灵敏度口径门禁（`tools\check-sensitivity.ps1`）。第 17 项 = 一键烧录（自动认板：没登记 / 受保护板一律拒绝）。菜单口径已同步成 **150 套 / 50 角色**，历史陈述（带日期那几条）与交接文档故意不动。
26. **改固件源码后必须全量重编当前档位表的全部固件**（当前 12 个 tag × zh/en = 24 份）：`powershell -NoProfile -ExecutionPolicy Bypass -File C:\AITOY\tools\build-all-profile-fw.ps1 -Force`（`-Force` 先删旧 bin 再编，编失败不留旧固件冒充成功）。单份日志 `_tmp\build-<lang>-<tag>.log`、汇总 `_tmp\build-profile-summary.csv`，一份 5~16 分钟。改了 `config.h` / `es8311_audio_codec.cc` / `esp_spot_board_push.cc` 这类文件**不重编 = 板上还是旧口径**，`tools\check-sensitivity.ps1` 第 6 段会当场把旧 bin 报出来。
  27. **玩偶"没反应"的第一判据：先看设备状态是不是 `idle`**（2026-10-08 上午定，血的教训）：抓开机日志，只要看到 `STATE: activating` + `E EspTcp: Failed to connect to <本机IP>:8002, code=0x71` + `Check new version failed, retry in 10/20/40/… seconds` 就是**本地云服务没起**（Docker Desktop 没启动 ⇒ `xiaozhi-esp32-server` 等四容器全下线 ⇒ 8002 的 OTA/激活接口不可达）⇒ **activating 状态下固件既不处理触摸、也不处理唤醒**，症状与"固件坏 / 板子坏"一模一样（我因此误判了一整晚，改了固件、换了板子、写了探针，全打偏）。起服务：`Start-Process "C:\Program Files\Docker\Docker\Docker Desktop.exe"` → 等到 `docker server` 起来 → `cd C:\AITOY\xiaozhi-server; docker compose -f docker-compose.full.yml up -d` → 确认 8000 / 8002 / 8003 三个口都在 LISTENING。顺序永远是：**先看设备状态 → 再看固件日志 → 最后才怀疑硬件**。配套只读体检工具 `tools\touch-raw-check.ps1`（一键烧项目自带 `example\simple_touch` 标定例程、逐通道统计原始值 min/max/跨度，直接判"手指按上去信号有没有进芯片"）。

   28. **自动判据只锚 `[OK]` + 一个稳定关键字，别锚整句**（2026-10-08 定，这是第三次撞上"假失败"）：`tools\auto-flash.ps1` 第 6 步用四条 ASCII 哨兵核对四步是否真跑完，其中找的是 `[OK] 四步都跑完了`，而 `tools\loadtest\prep-group.ps1:634` 现在打的是 `[OK] 全部完成 —— 按上面的体验卡 ①->④ 走一遍即可` ⇒ **整句对不上 ⇒ 四步实际全绿也 exit 1**（2026-10-08 上午烧 elf 台架板时撞上，`exit code 1` 吓人但烧录完全成功）。已放宽成 `\[OK\]\s*(四步都跑完了|全部完成)`（云端那条同时接受 `云端绑定|云端包`），并用**当次真实日志** `tools\loadtest\logs\auto-flash-20261008-100201.log` 回放验证。**两条配套规矩**：① 写判据只认 `[OK]` + 关键字，绝不复述整句（上游改一个标点就全线假失败）；② 看到"明明全绿却报 FAIL"，**先拿当次真实日志回放判据**再怀疑流程 —— 这次回放当场推翻了我"云端绑定写成云端包"的猜测（那条本来就命中，真凶只有"四步收尾"一句）。



## 2026-10-08 触摸失效复核（Codex）

本次真机确认：IO14 异常测量阻塞 SCAN_DONE，所有触摸 FSM 因而不再接收数据。临时排除 IO14 后，其余四通道实时采样与 0.050 档触发恢复。已加测量超时恢复与逐通道隔离，通用中文产品固件编译通过并临时上板：IO14 明确报错，IO3/IO9/IO13 触摸语音与 IO7 BGM 实际播放。IO14 自身异常来源仍待检查；不能把隔离后的恢复写成五触点全部验收通过。

旧“raw 固定=接线/硬件坏”“raw 动 1 个数=硬件正常”两种判据均作废。判定必须先确认采样有效；产品固件与标定例程共享 IDF/lowlevel/FSM，不能拿两者同症状排除共同软件故障。工具 `tools/analyze-touch-log.py` 和 `tools/touch-raw-check.ps1 -AnalyzeLog` 已固化回放判据。详见 [本次排查记录](排查_20261008_触摸失效与工作流程.md)。24/24 变体重编已完成并确认包含故障隔离标记，受保护板已按用户正式授权保留修复版；完整证据见该记录。


## 2026-10-10 灯圈语音控制 v2 与冷启动修复（DSH）

**展示板现状**：MAC `d0:cf:13:31:63:d4` / COM10 / `gnome_r10`·en，在板固件 = 批 2 灯效版 `sha256 09EBEFD4292ADA232C854547D0A120190FB86CA2E27ED139FBE06B94DEDD8615`（2,954,416 B），上一版 `FA174F02…`（批 1 触发放行版）与再上一版 `DE595BA4…`（shared-afe-v2）分别留作回滚锚点，备份在 `_tmp\app-flash-backups\20261010-142642-806\` 与 `-140808-090\`。

**板侧（esp-spot，加法式，未动既有语义）**：
- `main\led\circular_strip.{h,cc}`：`ApplyLighting(action, color, brightness, color2, repeat, interval_ms)` 六参重载（旧三参调用点行为不变）；新增 8 个效果 `alternating` / `split` / `heartbeat` / `chase` / `chase_reverse` / `rainbow_breathe` / `strobe` / `flash_n` 与 `faster` / `slower`（×0.7 / ×1.4，clamp 50–2000 ms，无动画时报 `no_active_effect` 并拒改 NVS）；默认节拍集中在 `LightingIntervalMsLocked()`（strobe 80 / heartbeat·chase·chase_reverse 100 / flash_n 150 / alternating 400 / 其余 250 ms）；`RenderLightingNoLock()` 逐像素渲染（static·breathe·cycle 数学与旧版逐位一致）；`GetLightingStatus()` JSON 扩到 768 B，新增 `color2` / `interval_ms` / `repeat`。
- `main\boards\esp-spot\esp_spot_board_push.cc`：MCP `self.light_ring.set` 增 `color2` / `repeat`(0–20) / `interval`(0 或 50–2000)，`color` 与 `color2` 双色校验，非法参数抛 `Invalid light ring action, color or parameter`。另有既有故障触点治理：测量超时 0x3fffff + **连续** 3 次超时才隔离单通道（`touch IO%lu quarantined…`），新增本地口令 `release pads` 一键解除隔离（`TouchGuardReleaseQuarantined`：fsm_stop → mask 放回 → fsm_start，失败自动回滚）。
- `main\audio\wake_words\custom_wake_word.cc`：本地 MultiNet 三段式安装（角色词 → 14 条灯光口令 → `release pads` → 6 条效果口令），每段独立回退，日志 `Shared AFE commands: 14 lighting + pads + effects`；断网也能用这 20 条英文命令。
- `main\application.cc`：`lighting:<op>` 本地就地生效（不开会话、不静音麦克风），`pads:release` 走 `Board::RequestTouchPadRelease()`。

**云端（`xiaozhi-server\patches\aitoy_lighting.py`，bind-mount，改动后已 recreate 容器）**：口令表扩到 119 种词形（含中文 开灯/关灯/交替闪烁/流水灯/心跳灯/爆闪/彩虹呼吸/交替闪红蓝/红蓝交替闪烁/双色分区红蓝/闪 N 下/快一点/慢一点）；英文数字词 one–twenty 与 `split|separate … A and B` 已补；裸速度词只在 60 秒灯光上下文内生效，普通聊天不劫持（`灯坏了` / `这个红灯真好看` / `turn off the music` 均 null）；`_confirmed` 按 mode/color/color2/repeat/brightness 逐项校验设备回执；**成功不播报**（以灯光变化为反馈），失败只播一句；不劫持时不影响正常对话与 TTS。

**验证证据**：离线 24 项测试全绿（`tests\test_lighting.py` 20 / `test_reply_limit.py` 2 / `test_asr_lighting_context.py` 2）；新门禁 `python tools\check-lighting-phrases.py` → 板侧 19 动作 / 本地 21 短语 / 云端 119 词形一致，exit 0；容器内夹具 `_tmp\lighting-v2-20261010\test_actual_effects_router.py` 走真实 `startToChat` + MCP 14 条命令 → `PASS … no success speech; mismatch answered`；启动核对日志 `_tmp\lighting-v2-20261010\verify-lighting-v2-boot.log`（`led output budget: count=8 max_rgb_sum=24`、`Shared AFE commands: 14 lighting + pads + effects`、`STATE: idle` @5880 ms、`Recognition resumed at 6342 ms`、无 panic；唯一 error 是既有的 `i2c.master: this port has not been initialized`）。

**遗留**：① IO14 仍每次开机 2060 ms 被隔离（baseline raw 1961908，其余通道 13213–18016）——引脚通路电气异常，非阈值问题，本板先隔离、等新板；② 改动**尚未传播到 150 套发布件**（`propagated_to_150=false`），按铁律 26 传播时须 `tools\build-all-profile-fw.ps1 -Force` 全量重编 24 份并跑 `check-profile-bins.py` + `check-sensitivity.ps1`；③ 灯效默认亮度预算仍是 `max_rgb_sum=24`，`strobe` 80 ms 的电流与发热未实测；④ 中文档位暂无本地词表（中文口令一律走云端）；⑤ 真机语音验收清单见 [灯效扩充 v2 方案](方案_20261010_灯光效果扩充_v2.md) §10、口令表见 [云端灯圈口令](云端灯圈口令_20261010.md)。
