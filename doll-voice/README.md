# 玩偶语音与人设生产线（doll-voice）

> 交付时间：2026-09-22 ｜ **2026-09-28 更新到 45 角色 × 中/英/西 = 135 套** ｜ 主文档：`..\ESP-Spot玩偶_交接文档_20260926.md`（**v3**）
> 本目录是**每玩偶的素材工厂**：一个角色 × 一种语言 = 一套「人设文案 + **16 条触摸/唤醒语音** + 唤醒词配置」，
> 每个角色另有 **3 首 BGM**（角色级、三语共用）。

## 0. 一句话现状

**45 角色 × 中/英/西 = 135 套全部备齐**（**15 个基础角色 + 30 个 SKU 角色**，构成见交接文档 v3 §4.1）：
135 份人设文案、**2160 个语音片段**（16 条/套；`verify-packs` **clips checked: 2160** + 结构 2160/2160 全绿）、
135 组唤醒词配置、**135 个资源包**（每包 **19 个 ogg** = 16 语音 + 3 BGM，2.94~3.17 MB）。
**已实机验收**：圣诞老人·中文（原型机）+ 2026-09-28 的播放行为 / 固件方案 B 验证（抽测套）；
**135 套的逐套上机验收还没跑**（见 §9）。
现役 TTS = **火山（豆包）2.0**（本地包与云端对话同源）；edge-tts 只作**回滚腿**（`make-pack-tts.ps1 -Engine edge`）。

---

## 1. 架构：一个 app + 每玩偶一份资源包

搞清楚这三点，后面所有命令都好理解：

1. **app（固件）只编一份**，与角色无关。所有角色差异都在 **assets 资源分区**里。
2. 资源分区里装三样东西：**SR 模型（srmodels.bin）+ `index.json`（唤醒词、阈值、语言）+ 触摸语音 ogg**。
   唤醒词不是编译进 app 的，而是构建时写进 `index.json` 的 `multinet_model.commands`，设备运行时读取
   （`main/audio/wake_words/custom_wake_word.cc` 的 `ParseWakenetModelConfig()`）。
3. 因此**换角色 = 换/烧资源分区**：量产时同一份 app 烧所有玩偶，只把每玩偶的 assets 包烧进去。
   `CONFIG_DOLL_LOCK_ASSETS`（默认开）会拒绝云端下发的资源包，避免覆盖每玩偶的唤醒词与语音。

```
触摸语音（本文档管）          唤醒词（本文档也管）
  doll-voice/<角色>/<语言>/ogg/*.ogg  ──┐
                                       ├─→ build-pack.ps1 ─→ packs/<角色>-<语言>-assets.bin ─→ 烧 assets 分区
  voices.json 的 wake/display/lang_code ┘
```

---

## 2. 目录结构

```
doll-voice/
├─ voices.json              ← **135 槽**（45 角色 × zh/en/es）的「音色 + 语速 + 变调 + 唤醒词」总表（唯一真源）
├─ make-pack-tts.ps1        ← 生成语音包（**默认火山腿**；`-Engine edge` 回滚；**`-OnlyKeys` 只渲新键**）
├─ make-all-packs.bat       ← 老脚本（失败也只 echo 一行、退出码恒 0）→ 用 `regen-all-volc.ps1` / `build-all-packs.ps1`
├─ build-pack.ps1           ← 按变体构建 assets 资源包（16 段语音 + 该角色 3 首 BGM + 唤醒词/显示名）
├─ build-all-packs.ps1      ← 一条命令重建 **135 个**资源包（如实报失败）
├─ verify-packs.ps1         ← 批量质检（片段齐全/时长/格式）
├─ show-pack.py             ← 审计已构建的资源包（打印包内 index.json：唤醒词/语言/阈值）
├─ make-checklist.ps1       ← 生成 **135 套**验收清单 `C:\AITOY\135套验收清单.md`（原名 21套验收清单.md，已改名）
├─ make-delivery-audio.ps1  ← 生成"方案一 交付音频包"（每角色 16 段 ogg + 3 首 BGM + mp3 + 清单 + README）
├─ make-voice-audition.ps1  ← 音色候选试听包（改音色前先给用户听：`-Round 1|2|3`）
├─ _archive/                ← 已下线素材（如原南瓜抱枕文案）
├─ packs/                   ← build-pack.ps1 的产物（assets 分区镜像；当前 **135 套全有**）
└─ <角色>/<语言>/
   ├─ lines.json            ← **16 条**台词（键名=固件查找的文件名）
   ├─ persona.txt           ← 人设·完整版（自建服务器 prompt 直接粘）
   ├─ persona-short.txt     ← 人设·精简版（en/es 才有；控制台字数受限时用）
   └─ ogg/                  ← 生成的 16 个语音片段（打包用这个目录）
（另有 `<角色>/bgm/bgm_1..3.ogg` + `来源与许可.txt`：**音乐不分语言**，同一角色的中/英/西三套包共用）
```

> 2026-09-26 清理：旧 Windows-SAPI 链路（`make-pack.ps1`、`roles.json`、`santa/zh/ogg-sapi/`）
> 已移到 `C:\AITOY\_archive\旧SAPI语音链路\` —— 那套出来的声音与现在的 edge 音色不是一套，
> 留在工程里容易被误烧进设备（听感上就是"之前的音色"）。

**16 个片段键名固定**（与 `main/doll_voice.cc` 对齐，换角色也不改名）：
`boot`（开机问候）、`wake`（唤醒应答）、`nose_1`/`nose_long`（IO3 鼻子·短按/长按）、`hat_1`（IO9 帽子）、
`belly_1..4`（IO13 肚子·轮换 4 条）、`neck_1`（IO14 脖子）、
`hand_1`/`hand_2`（手）、`foot_1`/`foot_2`（脚）、`head_1`/`head_2`（头）
—— **后 6 条不对应独立触摸引脚**（预留键，供硬件选型/后续映射；音频照常交付与验收）。
加新部位**不用改脚本**：`lines.json` 加了键，生成/打包/清单/验收脚本都按本套 `lines.json` 的键动态取。

> ✅ **BGM 已落地**（2026-09-26 接入、2026-09-28 铺满 45 角色）：摸**第 5 个触摸点 IO7** 随机播该角色的 3 首、
> 不连播同一首、该点不播台词；规格 **16 kHz / 24 kbps / −22 LUFS**（生成器 `make-bgm.ps1`，曲目表在脚本顶部 `$PLAN`）。
> 逐套要求：包内必须有 `bgm_1..3.ogg`（`show-pack.py` 见 `clips: 19`）；映射与复用规则见交接文档 v3 §3.4 / §8.2。

---

## 3. 常用命令

```powershell
cd C:\AITOY\doll-voice

# 1) 生成某角色某语言的语音包（结果在 <角色>/<语言>/ogg/）
powershell -NoProfile -ExecutionPolicy Bypass -File make-pack-tts.ps1 -Role bear -Lang zh

# 2) 直接装进固件（会清空 main\doll_voice_pack 后拷入，然后需重新 build）
powershell -NoProfile -ExecutionPolicy Bypass -File make-pack-tts.ps1 -Role bear -Lang zh -Install
#    装完先删 build\generated_assets.bin，再编译（资源包内容变了必须重打）

# 3) 批量重建（135 套，或只做指定角色）——用 .ps1 版（.bat 版退出码恒 0，不报错）
powershell -NoProfile -ExecutionPolicy Bypass -File regen-all-volc.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File regen-all-volc.ps1 -Only santa-zh

# 4) 按变体构建 assets 资源包（含该角色的唤醒词，量产换角色用）
powershell -NoProfile -ExecutionPolicy Bypass -File build-pack.ps1 -Role bear -Lang zh
#    → packs\bear-zh-assets.bin

# 5) 质检全部语音包（片段齐全/时长/格式/结构），异常返回非 0
#    当前口径：clips checked: 2160 + structure OK for 2160 of 2160 clips + all packs OK
powershell -NoProfile -ExecutionPolicy Bypass -File verify-packs.ps1

# 5b) 135 槽逐槽对账（唤醒词/音色/语速/变调/云端配方/资源包）——加角色或改 voices.json 后必跑
powershell -NoProfile -ExecutionPolicy Bypass -File ..\tools\check-consistency.ps1

# 6) 审计资源包（读包内 index.json，确认唤醒词/语言/阈值真的是要烧的那套）
#    当前口径：每个包应见 files: 21  clips: 19（16 语音 + 3 BGM）
python show-pack.py

# 7) 生成/刷新验收清单（改台词后重跑，保证纸面与包一致）
powershell -NoProfile -ExecutionPolicy Bypass -File make-checklist.ps1
#    → C:\AITOY\135套验收清单.md（135 套 × 唤醒词 / 16 段台词 / 3 句对话 / BGM）
```

**只补新部位（2026-09-28 新增用法）**：volc TTS **不可字节复现**，重跑会让已审听通过的音频变样，所以加
`hand_/foot_/head_` 这类新键时用 `-OnlyKeys`，**老键一条都不重渲染**：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File make-pack-tts.ps1 -Role bear -Lang zh -OnlyKeys hand_1,hand_2
#   列表里写了本套不存在的键 → 直接友好报错退出（不静默跳过）
#   不传 -OnlyKeys = 渲染 lines.json 的全部键（与加这个参数之前完全一致）
```

**验收（不需要重编固件）**：135 套的逐套上机验收走

```powershell
C:\AITOY\doll-test-21.bat            # 文件名保留 21，清单已是 135 套：全套 / 按语言 / 按角色(编号或 slug) / 单套
C:\AITOY\flash-assets.bat bear zh    # 或只烧某一套的资源分区（约 1 分钟）
```

脚本会自动：清残留监视器 → 等串口 → 写 assets 分区 → 抓 18 秒开机日志 → 自动核对
`voice pack: 16/16 clips present` 与 `Command: <唤醒词>...Action: wake`；然后提示你摸触摸点、说三句对话，
结果写进 `C:\AITOY\christmas-assets\test-results-YYYYMMDD.csv`，日志留在 `captures\`。
**退出时默认不刷回生产固件**（回车 = 不刷回；要刷回必须显式输 `Y`）。
清单与判据见 **`C:\AITOY\135套验收清单.md`**（原 21套验收清单.md）。

> **为什么流水线是这套**：SAPI 只有中/英两个音色、且做不出角色感 → 历史上先走 edge-tts（给了「真正的童声」：
> `en-US-AnaNeural`、`zh-CN-YunxiaNeural`），**2026-09-26 起全量切到火山（豆包）2.0**，与云端对话同源；
> `voices.json` 里保留的 `voice`/`rate` 字段与 `make-pack-tts.ps1 -Engine edge` 是回滚腿。
> 合成需要联网；偶发空返回/瞬时限流已用「最多重试 3 次 + 退避」兜住（见交接文档 v3 §7 坑 15）。

---

## 4. 135 槽总表（音色 / 语速 / 变调 / 唤醒词）

**真源 = `voices.json`**（45 角色 × zh/en/es = 135 槽），每槽字段：`engine`（现役 `volc`）/ `volc_voice` /
`speech_rate`（火山语速百分比）/ `pitch`（rubberband 变调系数，1.0 = 不变调）/ `fx`（滤镜链最前面的段，如幽灵的 `aecho`）/
`voice` + `rate`（**edge 回滚腿**）/ `name` / `wake` / `wake_display` / `lang_code`。
**逐槽音色请直接读 `voices.json`**（不再在本文抄一份，抄了就会过时）；基础角色的音色口味、30 个 SKU 的
复用规则与选品对照见交接文档 v3 §4.1 与 `C:\AITOY\选品-人设对照表_30套_20260928.csv`。

**45 角色清单（slug）**：
- 基础 15：`santa` `child` `bear` `reindeer` `duck` `pumpkin_pillow` `pumpkin_monster` `elf` `hat` `snowman` `rabbit` `cookie` `skeleton` `tree` `beard`
- SKU·复用型 21：`santa_r05` `santa_r27` `santa_r30` `elf_r06` `elf_r12` `reindeer_r07` `bear_r08` `tree_r09` `tree_r21` `snowman_r15` `snowman_r22` `snowman_r28` `beard_r17` `beard_r19` `beard_r20` `beard_r29` `hat_r29` `pumpkin_r23` `skeleton_r24` `cookie_r25` `rabbit_r26`
- SKU·新建 9：`gnome_r10` `gnome_r11` `gnome_r13` `gnome_r16` `gnome_r19` `gnome_r20` `mouse_r18` `kangaroo_r18` `elf_elder_r14`

> 历史表（**已过时**，2026-09-26 的 21 槽 edge 版）见 git 历史/`_archive`；现役 135 槽一律以 `voices.json` 为准。
> **变调必须两端同源**：`pitch` 是本地 rubberband 系数，云端在 `voice_fx.json` 里有**一一对应的配方**（由
> `make-voice-fx.py` 从 voices.json 自动派生）；**克隆 SKU 时 edge 回滚腿的 `rate` 要避开基线角色的键**（见交接 v3 §4.7 坑 2）。

| 角色 | 语言 | 音色 | rate | pitch | 唤醒词（设备识别） | 唤醒词显示 | 模型 |
|---|---|---|---|---|---|---|---|
| 圣诞老人 santa | zh | zh-CN-YunjianNeural | −6% | 1.0 | `sheng dan lao ren` | 圣诞老人 | cn |
| | en | **en-GB-RyanNeural** | −6% | 1.0 | `santa claus` | Santa Claus | en |
| | es | **es-ES-AlvaroNeural** | −6% | 1.0 | `santa claus` | Papá Noel | en |
| 圣诞小孩 child | zh | zh-CN-YunxiaNeural（男童） | 0 | 1.0 | `sheng dan xiao hai` | 圣诞小孩 | cn |
| | en | en-US-AnaNeural（童声，降调成男童） | 0 | **0.88** | `christmas kid` | Christmas Kid | en |
| | es | es-MX-DaliaNeural（升调成童声） | 0 | **1.18** | `christmas kid` | Niño de Navidad | en |
| 圣诞小熊 bear | zh | zh-CN-YunxiNeural | −8% | 1.0 | `sheng dan xiao xiong` | 圣诞小熊 | cn |
| | en | **en-US-BrianNeural** | −6% | 1.0 | `christmas bear` | Christmas Bear | en |
| | es | es-MX-JorgeNeural | −6% | 1.0 | `christmas bear` | Osito de Navidad | en |
| 圣诞麋鹿 reindeer | zh | zh-CN-XiaoxiaoNeural | +2% | 1.0 | `sheng dan mi lu` | 圣诞麋鹿 | cn |
| | en | en-US-AriaNeural | +6% | 1.0 | `christmas deer` | Christmas Reindeer | en |
| | es | es-MX-DaliaNeural | +6% | 1.0 | `christmas deer` | Reno de Navidad | en |
| 圣诞鸭子 duck | zh | zh-CN-YunxiaNeural（男童鸭） | +8% | 1.0 | `sheng dan ya zi` | 圣诞鸭子 | cn |
| | en | en-US-JennyNeural | +12% | **1.28** | `christmas duck` | Christmas Duck | en |
| | es | es-MX-DaliaNeural | +12% | **1.28** | `christmas duck` | Patito de Navidad | en |
| **万圣幽灵 ghost**<br>（原南瓜抱枕） | zh | **zh-CN-XiaoyiNeural** ＋回声 | −24% | **0.82** | `wan sheng you ling` | 万圣幽灵 | cn |
| | en | **en-US-AriaNeural** ＋回声 | −20% | **0.9** | `halloween ghost` | Halloween Ghost | en |
| | es | es-MX-DaliaNeural ＋回声 | −20% | **0.9** | `halloween ghost` | Fantasma de Halloween | en |
| 万圣南瓜怪 monster | zh | zh-CN-YunjianNeural | −7% | **0.68** | `nan gua guai` | 南瓜怪 | cn |
| | en | en-US-GuyNeural | −7% | **0.68** | `pumpkin monster` | Pumpkin Monster | en |
| | es | es-MX-JorgeNeural | −7% | **0.68** | `pumpkin monster` | Monstruo Calabaza | en |

> **加粗的 pitch** = 该槽位保留了变调/回声，云端必须靠 `xiaozhi-server\patches\voice_fx.json`
> 的配方跑同一条 ffmpeg 链（否则"触摸"和"对话"两副嗓子）。
> 南瓜怪的 −7%（不是 −6%）是为了让 `(voice, rate)` 与圣诞老人（同为云健）不撞配方键。
> 幽灵的 `wake` 从 `pumpkin pillow` 改成 `halloween ghost`，中文从 `nan gua bao zhen` 改成
> `wan sheng you ling` —— **换角色后必须重烧资源包**（`build-pack.ps1` → `flash-assets.bat`）。
> 唤醒词的真正来源是**资源包里的 `index.json`**（`custom_wake_word.cc` 的 `ParseWakenetModelConfig()`，
> 只有在资源分区没有 sr 模型时才回退到编译期 `CONFIG_CUSTOM_WAKE_WORD`）——所以换唤醒词**不用重编固件**，
> 烧一次 assets 分区即可（约 1 分钟）。

唤醒词阈值统一 **14**（=0.14；2026-10-09 圣诞小熊实物已验证冷启动和关闭通话后均可直接叫名，全部150套同步该配置。默认值在 `build-pack.ps1` 的 `$Threshold`；调整后必须更新全部资源包并运行 `doll-voice\verify-pack-contents.py` 与 `tools\check-wake-words.py`）。中文唤醒词用**拼音串**（`mn7_cn` 的既有可用写法），
英文用**普通英文文本**（esp-sr 文档：MultiNet6/7 的 API 只接受字素输入）。

---

## 5. ⚠️ 西语唤醒词：结论与三条路线

**实测结论：esp-sr 里没有西语 MultiNet 模型。** 本仓库 `components/esp-sr/model/multinet_model/` 只有
`mn3_cn / mn4_cn / mn5q8_cn / mn5q8_en / mn6_cn / mn6_en / mn7_cn / mn7_en`（外加两个空调专用 cn）——
**没有任何 `*_es` 模型**。所以西语版不能"用西语词直接唤醒"。

**当前采用的替代方案**：西语版沿用 **`mn7_en` 模型 + 英文唤醒词**（如 `santa claus`、`christmas deer`），
界面显示仍用西语名字（Papá Noel / Reno de Navidad）。选 `santa claus` 是因为它在西语国家本来通用。

**待实机验证（重要）**：西语口音说英文唤醒词，识别率尚未测试。验收方法：

1. 用测试菜单 8 烧一版西语包（或只烧该变体的 assets 包）；
2. 串口日志里确认唤醒词已注册：`CustomWakeWord: Command: <唤醒词>, Text: <显示名>, Action: wake`；
3. 让西语使用者用正常口音说 10 次，统计成功次数与误触发；
4. 成功 <8/10 就走下面某条路线。

**三条备选路线**（按成本排序）：

| 路线 | 做法 | 代价 |
|---|---|---|
| ① 换短促英文词 | 把 `christmas deer` 换成更易发音的 `santa`/`reindeer` 等 | 0 成本，但更易误唤醒（词越短越容易） |
| ② 西语市场改「触摸唤醒」 | 不做语音唤醒，摸玩偶即进入对话（现有触摸+本地语音已具备） | 0 成本，改产品交互定义 |
| ③ 付费定制唤醒词 | 找乐鑫定制 WakeNet（可训练非中英语种），2~3 周 | 付费；或等 esp-sr 出西语 MultiNet |

> 判定阈值建议写进产品文档：**西语版唤醒成功率 <80% 就不要宣传"语音唤醒"**，改用路线 ②。

---

## 6. 音色对照表

### 6.1 本地语音包（现役 = 火山；edge 为回滚腿）

见 §4。**本地包和云端对话用同一把嗓子**，现役（火山）机制是：
- 本地：`make-pack-tts.ps1` 调 `volc_tts.py` 合成 → ffmpeg `fx（如回声） + rubberband 变调 + loudnorm -18` → ogg；
- 云端：`patches\REDACTED.py`（单 Key 鉴权 + 同源后期）+ `patches\aitoy_tts_fx.py`
  （流式回声 FIR + 火山原生 pitch 换算）+ `patches\voice_fx.json`（**106 条配方**，由 voices.json 派生）
  → **同一条链**；服务器日志有 `[aitoy] 同源后期已装配 ...`；
- 语速：云端用火山原生标度（补丁用原始 `ttsRate` 覆盖上游的 edge 百分比换算）；
- **回滚腿**：`voices.json` 的 `voice`/`rate` + `-Engine edge` + 云端 `tts_model_id` 改回 `TTS_EdgeTTS`（键 `(voice, rate)`）。
- 对账：`..\tools\check-consistency.ps1`（135 槽：唤醒词/音色/语速/变调/配方/资源包 6 项；应"共 135 槽：全部一致"）。

> 为什么不是"pitch 全归 1.0"：试听后发现几个角色的性格就是靠变调（南瓜怪 0.68、鸭子 1.28、幽灵的回声），
> 归 1.0 会把已验收的声音改掉。所以改成"变调保留 + 云端复刻同一条链"，比归 1.0 更彻底。
> 代价：首字延迟 +约 0.5 秒（每句多跑一次 ffmpeg）；上游升级后 `edge.py` 的替换品要重新对照一次。

### 6.2 云端对话音色

**线路 A · 小智官方控制台 —— 只作演示，不进产品音色矩阵**（2026-09-26 定位）
它只有 55 个音色、且**填不了 edge 音色名**，所以它那条线的"对话声音"和"本地声音"天生对不上。
产品一致性只保证 **自建线**；小智线演示时在 55 个里挑语气最接近的即可，别承诺两者一致。

| 角色 | 小智线演示建议音色 |
|---|---|
| 圣诞老人 | 「幽默大爷」类（用户已验收过）或「渊博小叔」 |
| 圣诞小孩 | 童声类 |
| 圣诞小熊 | 憨厚/低沉男声 |
| 圣诞麋鹿 | 年轻有活力 |
| 圣诞鸭子 | 活泼/夸张 |
| 万圣幽灵 | 低语/气声类（越飘越好） |
| 万圣南瓜怪 | 「熊二」或沙哑男声 |

**线路 B · 自建服务器（现役 = 火山（豆包）2.0，与本地包同一把嗓子；edge 为回滚腿）**

| 项 | 值 |
|---|---|
| 现役音色 | **火山（豆包）2.0**——`voices.json` 的 `volc_voice`，**135 个**智能体各指一位（改法：`tools\loadtest\apply-voice-matrix.ps1`） |
| 音色行 | 现役走 `TTS_HuoshanApiKey`（火山，单 Key）；**回滚腿**是 `ai_tts_voice` 表里 `TTS_EdgeTTS00xx`（中文 6 个）与 `TTS_EdgeTTS91xx`（英/西，本项目加的） |
| 想要更多音色 | 智控台目录里有 **242 个音色 / 21 家 provider**（火山 111、MiniMax 37、阿里 37、讯飞 14…）；付费采购参考 `doll-product\内部报价与成本表.md`（火山声音复刻 28~138 元/音色） |
| 换 provider 的代价 | 每条合成腿都要重新对齐"本地包"，建议只在 edge 真的做不出角色感时才换 |

---

## 7. 人设文案怎么用（135 套 × 2 种长度）

| 文件 | 长度（字符） | 用在哪 |
|---|---|---|
| `persona.txt` | zh 1248~1693；en 4218~5730；es 4495~6052 | **自建服务器** `xiaozhi-server\data\.config.yaml` 的 `prompt: \|` 块（无字数限制）；也可作为人设母版 |
| `persona-short.txt` | en/es 各 2424~2999 | **小智控制台「角色介绍」**这类有字数限制的输入框（zh 版人设本身就精简，故无 short 版） |

> 中文人设能塞进 1700 字是因为中文信息密度高；同样的内容用英文/西语写会膨胀到 4000+，
> 所以 en/es 额外准备了精简版，**两版的角色设定与安全底线完全一致**，区别只在知识细节的多少。

**必做的两件事**

1. **替换占位符**：所有 `〔孩子名字〕〔年龄〕〔爱好〕〔礼物〕〔家人称呼〕〔家里规矩〕` 必须换成真实信息，
   否则"它真的认识我"的效果出不来（这是产品演示里最打动人的一点）。
2. **看一眼版权与安全底线**：老歌只哼公有领域旋律，近现代歌（Rudolph 1949 / Frosty 1950 / White Christmas 1942 /
   Feliz Navidad 1970）**只说名字和故事、不唱歌词**；**135 套**都写了同一组底线——不承诺现实礼物、不问隐私
   （住址/学校/电话/密码）、不聊恐怖暴力成人内容、21 点后往睡觉方向收尾、万圣两个角色额外要求"装吓人不真吓人"。

**中文 7 套的角色分工**（原型 7 个基础角色的知识面刻意错开；现役 45 角色的分工见各自 `persona.txt`）：

| 角色 | 人设侧重 |
|---|---|
| 圣诞老人 | 全量圣诞知识（来历/习俗/歌/礼物/问答）——旗舰款 |
| 圣诞小孩 | 工坊日常、游戏与手工、写信，同龄口吻 |
| 圣诞小熊 | 烘焙与包装、姜饼配方、冬眠与保暖、慢下来的价值 |
| 圣诞麋鹿 | 八只驯鹿名字、星星与雪地辨路、勇气（怕高但出发） |
| 圣诞鸭子 | 圣诞歌与合唱、发声练习、鸭子冬天常识 |
| **万圣幽灵** | 幽灵/影子的科学解释（风、老木头、回声）、怕黑安抚法、万圣节萌鬼来历 |
| 万圣南瓜怪 | 冷笑话与谜语、萨温节来历、南瓜/蝙蝠/猫头鹰小知识 |

---

## 8. 规格与质检

> ⚠️ **音色一致性约定（重要）**：一个玩偶"**触摸时的声音**"（本地包）和"**对话时的声音**"（云端 TTS）**必须是同一位音色**，
> 否则同一个角色会出现两副嗓子。落地方式：
> - 本地包音色 = `voices.json` 里该角色该语言的 `voice`；
> - 云端音色 = 智控台里对应智能体的 `tts_voice_id`（完整版模式下由它下发 `private_voice`）；
> - **改任一侧都必须同时改另一侧**：改 `voices.json` 后用 `make-pack-tts.ps1` 重生成包，
>   并同步改智控台该智能体的音色（或用 `tools\loadtest\sweep_variants.ps1` 跑一遍，它会断言"云端音色 == 本地包音色"并报警）。
> - 2026-09-23 的旧核对：**当时的 21 套全部一致**（中/英/西三语、7 角色）。
> - **现役口径（2026-09-28）**：`..\tools\check-consistency.ps1` 逐槽对账 **135 槽全部一致**（唤醒词/音色/语速/变调/配方/资源包 6 项；报表 `christmas-assets\consistency-20260928.csv`）。

**固件播放格式（不可随意改）**：Opus-in-OGG、**16 kHz 单声道**、**60 ms 帧**、24 kbps；
响度对齐到 **−18 LUFS**（与原型机验收过的包同档，避免"新音效比旧的响一截"）。
固件按文件里声明的采样率重建 Opus 解码器，帧长写死 60 ms，所以这两个参数是硬要求。

**质检命令与判据**：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File verify-packs.ps1
```
- 每套必须有 **该套 `lines.json` 登记的全部片段（现役 16 个）**，缺一即报错（缺片段时固件会静默不播）；
- 触摸台词设计值 3~5 s，质检线 **6.0 s**；`boot` 因为要自报家门，放宽到 **7.0 s**；
- 结构用 `christmas-assets\check_ogg_structure.py` 逐个校验（OggS 分页 / OpusHead / 60 ms 帧 / rate=16000）。

**2026-09-28 全量质检结果（135 套，全绿）**：

```
pack                 clips   total     longest  state
------------------------------------------------------------------
santa/zh                16       216K    5.74s  OK
santa/en                16       169K    4.14s  OK
santa/es                16       141K    3.42s  OK
...（45 角色 × 3 语，共 135 行）
gnome_r20/es            16       204K    4.59s  OK
------------------------------------------------------------------
clips checked: 2160       structure OK for 2160 of 2160 clips       all packs OK
```

即：**2160 个片段齐全、格式（16 kHz / 60 ms 帧）全部合规**；单套 116.5~290.8 KB，最长片段 ≤6.12 s
（`pumpkin_pillow/es`，幽灵类放宽回声尾巴；其余套 ≤6.0 s，`boot` 线 7.0 s）。
完整清单/日志：`_logs-verify135-20260928.log`。

**关于 santa/zh（原型机那套）**：它最初的 10 条台词是**用户已实机验收过的文案**（旧 SAPI → edge），
2026-09-28 已按 16 条结构补齐并**全量重渲**（最长 5.74 s，原先超线的 `hat_1` 6.51 s 已解决）。
旧 SAPI 版仍留在 `santa/zh/ogg-sapi/`（`_archive`）可查。

**资源包尺寸与分区**：单套资源包 **2.94~3.17 MB**（1 个 MultiNet 模型 + 16 条语音 + 3 首 BGM + `index.json`），
**135 包合计 409.5 MB**（汇总 `_packs-summary.csv`）。板子用 `partitions/v2/16m.csv`，**assets 分区 8 MB**
→ 单角色余量充足；**要在一块板上塞多套仍不现实**（同语言模型在 135 套里是重复的，量产时应把模型按语言共享）。

**包内自检**（`python show-pack.py`，真实输出）：

```
bear-en-assets.bin
  size      : 3189204 bytes
  checksum  : 0x2B8B   files: 21   clips: 19
  language  : en
  threshold : 0.14
  wake word : 'christmas bear' -> display 'Christmas Bear' (wake)

bear-zh-assets.bin
  size      : 3108622 bytes
  checksum  : 0x1485   files: 21   clips: 19
  language  : cn
  threshold : 0.14
  wake word : 'sheng dan xiao xiong' -> display '圣诞小熊' (wake)
```

这几行说明三件事：唤醒词与阈值确实进了包（阈值 0.22）；`clips: 19` = 16 条语音 + 3 首 BGM（少一条就说明包不全）；
西语/英语包走 `en` 模型（西语没有 MultiNet 模型，就是我们选的替代方案）。
⚠️ 解析角色名的正则必须带 `0-9`（`^[a-z0-9_]{1,24}-(zh|en|es)-assets\.bin$`），否则 `rNN` SKU 会"看不见"（交接 v3 §4.7 坑 1）。

---

## 9. 未完成 / 待你决定

| # | 事项 | 说明 |
|---|---|---|
| 1 | **135 套的逐套实机验收** | 真机验过的是：圣诞老人·中文（原型机）+ 2026-09-28 的播放行为/方案 B 抽测。逐套流程：菜单第 4 项 / `doll-test-21.bat`（默认不刷回生产固件），判据见 `..\135套验收清单.md` |
| 2 | **西语唤醒词实机测试** | 见 §5（西语仍走 `mn7_en` + 英文唤醒词）；结论影响西语版能否宣传"语音唤醒" |
| 3 | ~~火山角色音色采购~~ | ✅ 已完成：2026-09-26 起**全量切火山**，135 槽音色在 `voices.json` 定稿（用户逐轮试听） |
| 4 | ~~21 个云端智能体~~ | ✅ 已完成：云端 **135 个** `ag_<角色>_<语言>`（`*_es` 45 个走百炼 ASR）；新增 90 槽 sweep 90/90 |
| 5 | **量产烧录流程固化** | 同 app + 每玩偶 assets 包（`packs\*.bin`，135 个）+ `CONFIG_DOLL_LOCK_ASSETS` 防覆盖；**烧完固件必补烧资源包**（否则被 build 默认包覆盖，交接 v3 §6） |
| 6 | **方案 B 之后的固件回归** | 方案 B 改的是共享固件 → 4 个变体都要重编重验（本地音频播放期间不上行的成对日志，见交接 v3 §4.4） |

> 相关文档：`..\ESP-Spot玩偶_交接文档_20260926.md`（**v3 主文档**：全貌与密钥）、`..\ESP-Spot开发指南.md`（操作手册）、
> `..\christmas-assets\`（圣诞音效与校验脚本）、`..\doll-product\`（产品与报价）。
