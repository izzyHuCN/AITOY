# 第二批：素材来源与许可核对（LICENSING.md）

本文件是第二批只读盘点的第一手记录。**只抄录被读文件字面上写了什么，不做法律判断、不替任何一方作合规承诺。**
凡文件里没写的，一律记 `unknown`，不推定。

- 生成时间：2026-10-24
- 输出目录：`C:\AITOY-CLOSEOUT-20261024\reports\harness\batch2\`
- 机器可读台账：`LICENSES.csv`（244 行数据 + 1 行表头，UTF-8 带 BOM，7 列）
- 上一批（批一）产物保留在 `C:\AITOY-CLOSEOUT-20261024\reports\harness\`（`files.jsonl` / `FINDINGS.md` / `DONE.json`）

---

## 0. 本批读了什么、没读什么

### 0.1 允许读取并已实际打开正文的文件（共 57 个）

| 目录 | 文件数 | 已读正文的文件 |
|---|---:|---|
| `D:\总\BGM全量_20260928` | 227 | `00_说明.txt` + 45 份 `02_ogg原文件\<角色>\来源与许可.txt` = 46 |
| `C:\AITOY\BGM素材` | 42 | `README.md`、`圣诞小孩候选\README.md`、3 份 `候选表_*.csv`、3 份 `素材清单.csv` = 8 |
| `C:\AITOY\christmas-assets` | 73 | `README.md` = 1 |
| `D:\总\机械狗最终版_实体遥控与网页操控\动作音频`（批一已读，本批复用） | — | `source-license-ledger.csv`、`selection-confirmed.md` = 2 |

### 0.2 只列目录、未读正文的文件

- `D:\总\BGM全量_20260928` 的 135 个 `.ogg`、45 个试听 `.mp3`、`01_清单.csv`
- `C:\AITOY\BGM素材` 的 17 个完整原曲 `.mp3`、17 个 `clip\` 剪版 `.mp3`
- `C:\AITOY\christmas-assets` 的 5 个 `.ogg`、`apply-voice.bat`、`check_ogg_structure.py`、`captures\` 与各类 CSV/MD 报表
- 二进制内容一律未解码、未验听。

### 0.3 本批明确没做的事

- 没有联网、没有登录任何外部平台、没有抓取或"顺便找新素材"。
- 没有解压任何压缩包、没有执行任何来源目录里的脚本。
- 没有转码、没有验听、没有改任何一个字节。
- 没有读密钥、凭据、`.env`、私钥文件。
- 没有对锁形许可、商用范围、署名是否"足够"作出法律结论。

---

## 1. 结论摘要（按素材族）

| 素材族 | 数量 | 来源（文件字面） | 许可（文件字面） | 署名义务 | 证据状态 |
|---|---:|---|---|---|---|
| 玩偶 BGM（45 角色 × 3 首） | 135 ogg（内容仅 45 首，17 个不同曲目） | Pixabay | Pixabay Content License：可商用、免署名；不可把原曲当素材转售或再分发 | 无（免署名） | ✅ 逐角色授权文本 + 逐曲来源页 |
| 玩偶 BGM 试听副本 | 45 mp3 | 同上 | 同上 | 无 | ✅ |
| 三语交付包内 BGM 副本 | 405 ogg + 405 mp3 + 45 份授权文本 | 同上 | 同上 | 无 | ✅ 哈希级同源（批一核对） |
| 狗端动作音频 | 14 段嵌入（ledger 22 条候选） | ccMixter ×3 / OpenGameArt ×8 / 本地 DSP 原创 ×10 / 未使用风险项 ×1 | CC BY 3.0 ×3、CC0 1.0 ×8、本地原创视同 CC0 ×10、风险项 1 | **必须署名 3 首** | ✅ 逐条 ledger（含来源 URL、许可 URL、下载日期） |
| 设备 UI 提示音（chime） | 2 ogg | 本地程序生成，无语音 | 文档未写再分发条款 | 无声明 | ⚠️ 生成链已归档，条款 unknown |
| 设备原厂提示音（stock） | 3 ogg | **原厂**（无厂商名、无许可声明） | unknown | unknown | ⚠️ unknown |
| 角色语音（45 角色 × 16 条 × 3 语） | 见交付包 | README：直接制作的原声 | 文档未写第三方权利 | 无声明 | ⚠️ 本批只据字面，未核生成链 |

---

## 2. 玩偶 BGM：Pixabay（45 个角色目录 / 17 个不同曲目）

### 2.1 证据链（可逐级回溯）

```
00_说明.txt                                  ← 打包口径、许可总述、"135 ogg 只有 45 个不同内容"
  └─ 02_ogg原文件\<角色>\bgm_1..3.ogg         ← 交付用 30s 原文件
  └─ 02_ogg原文件\<角色>\来源与许可.txt       ← 该角色 3 首的曲名 + 作者 + "Pixabay"
       └─ C:\AITOY\BGM素材\*\素材清单.csv     ← 逐曲来源页 URL、音频直链、原曲时长、许可、截取窗口
            └─ C:\AITOY\BGM素材\*\*.mp3       ← 完整原曲本地副本（私备）
```

### 2.2 授权文本的实际情况（重要缺陷，见 §7.1）

- `02_ogg原文件\` 下共 45 个角色目录，**每个目录都有一份 `来源与许可.txt`（45 个文件）**；
- 但按 SHA256 只有 **15 种不同文本**（510–559 B）：`11 + 5 + 4 + 3 + 3 + 2×10`；
- 原因是 **30 个 SKU 角色目录的授权文本是从其基线角色整份复制的**，连第一行角色名都没改
  （例：`02_ogg原文件\gnome_r10\来源与许可.txt` 第一行仍写 "beard 的背景音乐……"，见 `00_说明.txt` 末尾"旁证"段）。
- 授权文本本身**不含 Pixabay 曲目 URL**，只有"曲名 + 作者 + Pixabay"；**逐曲 URL 在同一批的另一份文档里**（`素材清单.csv`）。

### 2.3 逐曲清单（17 首，全部在 `素材清单.csv` 中找到来源页）

| # | 曲名（授权文本字面） | 作者 | 原曲时长 | 来源页（`素材清单.csv`） | 用于角色组 |
|---|---|---|---:|---|---|
| 1 | Jingle Bells | brolefilmer | 128.8 s | https://pixabay.com/music/christmas-jingle-bells-12255/ | child/bear/cookie/duck/elf/hat/rabbit/reindeer/skeleton/snowman/kangaroo/mouse 共 21 个目录 |
| 2 | Jingle Bells - Free Music Archive/Pixabay | brolefilmer | 128.8 s | 同上 | santa/beard/tree/elf_elder/gnome 共 19 个目录 |
| 3 | Playful Christmas - Holiday, Classical, Kids, Optimistic | Sonican | 114.3 s | https://pixabay.com/music/christmas-playful-christmas-holiday-classical-kids-optimistic-443269/ | bear/cookie/hat |
| 4 | We Wish You A Merry Christmas | NastelBom | 79.2 s | https://pixabay.com/music/christmas-we-wish-you-a-merry-christmas-452819/ | bear/cookie/hat |
| 5 | Christmas Upbeat (Happy New Year Background) | DELOSound | 90.0 s | https://pixabay.com/music/christmas-christmas-upbeat-happy-new-year-background-272585/ | santa/beard/tree/elf_elder/gnome |
| 6 | Merry Christmas | JoyInSound | 63.5 s | https://pixabay.com/music/christmas-merry-christmas-403360/ | santa/beard/tree/elf_elder/gnome |
| 7 | Kids Christmas - Christmas Background | The_Mountain | 102.6 s | https://pixabay.com/music/christmas-kids-christmas-christmas-background-449469/ | child/snowman/kangaroo |
| 8 | Magical Christmas Merry Holiday Bells | alex-morgan | 55.3 s | https://pixabay.com/music/christmas-magical-christmas-merry-holiday-bells-587379/ | child/snowman/kangaroo |
| 9 | Christmas Magic Story | ZhenyaVegasMusic | 112.7 s | https://pixabay.com/music/christmas-christmas-magic-story-434239/ | duck/rabbit/mouse |
| 10 | Merry Christmas | leberch | 101.0 s | https://pixabay.com/music/christmas-merry-christmas-436999/ | duck/rabbit/mouse |
| 11 | Christmas - Winter Days (51Sec) | tape-echo | 51.4 s | https://pixabay.com/music/christmas-christmas-winter-days-51sec-596027/ | elf/reindeer |
| 12 | Christmas Party Time | BFCMUSIC | 89.2 s | https://pixabay.com/music/christmas-christmas-party-time-249613/ | elf/reindeer |
| 13 | Halloween - Halloween Music | Tatamusic | 57.1 s | https://pixabay.com/music/scary-childrens-tunes-halloween-halloween-music-599000/ | pumpkin_monster/pumpkin_pillow/skeleton |
| 14 | Spooky Halloween | SOULFULJAMTRACKS | 40.5 s | https://pixabay.com/music/scary-childrens-tunes-spooky-halloween-586106/ | pumpkin_monster/pumpkin_r23/skeleton |
| 15 | Spooky Halloween | The_Mountain | 127.8 s | https://pixabay.com/music/scary-childrens-tunes-spooky-halloween-152254/ | pumpkin_monster/pumpkin_r23/skeleton |
| 16 | Halloween (horror scene) | SolarFLEX | 48.0 s | https://pixabay.com/music/horror-scene-halloween-577933/ | pumpkin_pillow |
| 17 | Spooky Halloween Background | BFCMUSIC | 78.0 s | https://pixabay.com/music/scary-childrens-tunes-spooky-halloween-background-598622/ | pumpkin_pillow |

**另有一首已下载但未入库**：`We Wish You A Merry Christmas (alex-morgan)` / alex-morgan，55.3 s，https://pixabay.com/music/christmas-we-wish-you-a-merry-christmas-545501/（在 `圣诞组补充\素材清单.csv`，但 15 套授权文本里没有任何角色用到它）。

### 2.4 许可原文（逐字，来源 `02_ogg原文件\<角色>\来源与许可.txt` 第 2 行）

> 许可：Pixabay Content License —— 可商用、免署名；不可把原曲当素材转售或再分发。

`C:\AITOY\BGM素材\*\素材清单.csv` 的"许可"列原文：

> Pixabay Content License（可商用、免署名；不可转售或再分发原曲）

`00_说明.txt` 原文：

> 【来源与许可】素材来自 Pixabay，Pixabay Content License —— 可商用、免署名；不可把原曲当素材转售或再分发。逐首作者见各角色 来源与许可.txt。

**本批没有找到 Pixabay 官方许可页的本地副本**（只有上述转述文字）。日后若需对外举证条款全文，需要另行存档官方页面——本批按规则不联网。

### 2.5 私备状态

| 对象 | 状态 |
|---|---|
| 17 首完整原曲 | ✅ 本地保有：`C:\AITOY\BGM素材\圣诞小孩候选\`(6) / `圣诞组补充\`(6) / `万圣组候选\`(5)，共 17 个 mp3（1.3–4.1 MB/首） |
| 17 个 30 s 剪版（对账用） | ✅ `各候选目录\clip\`，**每份都恰好 481,114 B** |
| 交付用 30 s ogg | ✅ `D:\总\BGM全量_20260928\02_ogg原文件\`（135 个，45 个唯一内容） |
| 试听 mp3 | ✅ `03_mp3试听\`（45 个，96 kbps） |
| 原始下载脚本 | `doll-voice\fetch-bgm.ps1`（README 记载，固定在 `cdn.pixabay.com`，带 Referer）——**本批读取范围外，未核实体** |

---

## 3. 三语交付包里的 BGM 副本（覆盖关系）

批一已用 SHA256 核对：三个语言包内 `bgm\` 下的文件与 `D:\总\BGM全量_20260928` 同名文件**逐字节相同**。本批复核（不许读二进制也可用批一哈希）：

| 语言包 | `bgm\*.ogg` | `bgm\mp3\*.mp3` | `bgm\来源与许可.txt` |
|---|---:|---:|---:|
| `D:\总\交付素材_方案一_中文音频` | 135 | 135 | 15 |
| `D:\总\交付素材_方案一_英文音频` | 135 | 135 | 15 |
| `D:\总\交付素材_方案一_西语音频` | 135 | 135 | 15 |
| 合计 | 405（去重后 45 个哈希） | 405 | 45（去重后 15 个哈希） |

- 405 个包内 ogg → **只有 45 个不同 SHA256**；45 份包内授权文本 → **15 个不同 SHA256，且集合与 BGM全量 的 15 套完全相同**。
- 因此 §2 的逐曲结论对三个交付包**整体适用**；`LICENSES.csv` 里用 3 行"整包"记录这一覆盖关系。
- 语言包内另有 855 个 `.mp3`（每角色 19 个：16 条语音 + 3 首 bgm）与 855 个 `.ogg` 语音，属语音族，见 §5.3。

---

## 4. 狗端动作音频：CC BY 3.0 / CC0 / 本地原创

### 4.1 台账文件

- `D:\总\机械狗最终版_实体遥控与网页操控\动作音频\source-license-ledger.csv`（22 条数据行，列：file/title/artist/source_url/license/license_url/download_date/evidence_command/notes）
- `…\动作音频\selection-confirmed.md`（97 行，用户确认的曲目→动作映射对账）
- `…\动作音频\署名与许可说明.md`（7 行，面向交付的署名说明）

### 4.2 三条 CC BY 3.0（**必须保留署名**）

| 曲名 | 作者 | 来源 | 用在哪（`语音BGM_交付说明.md` 的动作映射） |
|---|---|---|---|
| Reverie (small theme) | _ghost | https://ccmixter.org/files/_ghost/25389 | `turn_loop`：左转 `l` / 右转 `d` / 打招呼 `g` |
| 181007 nanoloop Cm7 01 | Morusque | https://ccmixter.org/files/Nurykabe/12083 | `roll_loop`：前翻 `f` / 后翻 `k` / 左右翻滚 `L` `R` |
| Spinnin' | Alex (AlexBeroza) | https://ccmixter.org/files/AlexBeroza/32423 | 锻炼四段 `exercise_prep/body/peak/finish` |

ledger 对这三条的许可字段原文均为：

> CC BY 3.0 (署名; 可商用/剪辑/循环/混音/离线分发; **必须保留署名**)

并且 ledger 的 notes 列自带提醒，例如 `***需署名: (c) Morusque / ccMixter / CC BY 3.0***`。

### 4.3 八条 CC0 1.0（无署名义务）

| file | 曲名 / 作者 | 来源 | 是否进了交付 |
|---|---|---|---|
| A2-walk-crystal-cave.mp3 | Crystal Cave (song18) / cynicmusic | https://opengameart.org/content/crystal-cave-song18 | ✅ 前进/后退 `walk_loop` |
| C1-greet-town-theme.mp3 | Town Theme (RPG) / cynicmusic | https://opengameart.org/content/town-theme-rpg | ❌ 未进成品 |
| D1-trick-battle-theme-a.mp3 | Battle Theme A / cynicmusic | https://opengameart.org/content/battle-theme-a | ❌ 未进成品 |
| E2-workout-field-of-dreams.mp3 | The Field of Dreams / pauliuw | https://opengameart.org/content/the-field-of-dreams | ❌ 未进成品（`selection-confirmed.md`：E1/E2 未使用） |
| F7-hold-loading-futuristic.mp3 | Loading Screen Loop (b423b42) / HaelDB | https://opengameart.org/content/loading-screen-loop | ❌ 未进成品 |
| F8-hold-loading-trem.mp3 | Loading Screen Loop (Trem) / HaelDB | 同上 | ❌ 未进成品 |
| A4-trick-5-action-chiptunes.zip | 5 Action Chiptunes / SubspaceAudio (Juhani Junkala) | https://opengameart.org/content/5-chiptunes-action | ❌ **下载不完整**，未使用 |
| F1-nes-shooter-WAV.zip | NES Shooter Music / SketchyLogic | https://opengameart.org/content/nes-shooter-music-5-tracks-3-jingles | ❌ **下载不完整**，未使用 |

### 4.4 十条本地原创（DSH 本地 DSP，`scripts/bgm-synth.py`）

ledger 的许可字段原文：`原创作品, 无第三方权利, 视同 CC0 自由使用`，许可 URL 记 `(无第三方许可页; 见 README 第5节)`。

A1（walk 备选）、B1（舞蹈预留，未接动作）、D2（倒立 7s）、E1（锻炼整段，**未使用**）、F1 完成音、F2 取消音、F3 故障音、F4 撒尿、F5 蛙跳、F6 倒立保持。

### 4.5 一条自评风险项（**未交付，务必不要复用**）

`C3-alt-menu-awesomeness.mp3` / Menu Music (awesomeness) / mrpoly / https://opengameart.org/content/menu-music

ledger 原文：

> 页面标注 CC0, 但作者自述使用 Apple Loops 素材 -> 再分发权存疑, 不推荐交付

本批核对：该曲**没有**出现在任何交付物（ledger 标注"备选(未进 6 方向主表)"，`selection-confirmed.md` 的映射表也没有它）。记录在案是为了防止日后有人从 ledger 里顺手把它拿进产品。

---

## 5. 自制 / 生成 素材

### 5.1 设备 UI 提示音（2 条，程序生成）

- `C:\AITOY\christmas-assets\ogg\popup.ogg`（1,612 B）、`ogg\success.ogg`（4,419 B）
- `README.md` 原文：`ogg\` 是 "chime 音效源（popup.ogg / success.ogg）"，**"程序生成，无语音"**
- 生成链（`make_christmas_sounds.py` + `make-ogg.bat`）已归档到 `C:\AITOY\_archive\旧SAPI语音链路\`
- 文档**没有写再分发条款** → `public_redistribution_status = unknown`

### 5.2 设备原厂提示音（3 条，stock 模式还原源）

- `original\popup.ogg`（1,148 B）、`original\success.ogg`（2,012 B）、`original\wificonfig.ogg`（3,155 B）
- `README.md` 只写"原厂三个提示音""stock 的还原源"，**没有厂商名、没有许可声明** → 全部 `unknown`

### 5.3 角色语音（45 角色 × 16 条 × 3 语）

`D:\总\交付素材_方案一_中文音频\README.md` 原文要点：一套 16 条 = 1 条开机问候 + 1 条唤醒回答 + 14 条触摸反馈；"全部为直接制作的原声"；文件名不可改（固件按文件名取）。

- 本批按字面记为**自制**，未发现任何第三方许可声明；
- 但**未核对生成链**（`doll-voice\` 不在本批读取范围），也**未核是否含第三方采样/音源**；
- 因此 `LICENSES.csv` 里这三行只断言"README 说直接制作"，不断言权利清洁。

---

## 6. 公有再分发限制（逐条抄录，不作解释）

| 许可 | 原文 | 出现在 |
|---|---|---|
| Pixabay Content License | 可商用、免署名；**不可把原曲当素材转售或再分发** | 45 份角色授权文本 / 3 个包 README / 3 份素材清单 / `00_说明.txt` |
| CC BY 3.0 | 署名; 可商用/剪辑/循环/混音/离线分发; **必须保留署名** | `source-license-ledger.csv` 3 行 |
| CC0 1.0 | 公有领域奉献; 可商用/剪辑/循环/混音/离线分发; **无署名义务** | `source-license-ledger.csv` 8 行 |
| 本地原创（视同 CC0） | 原创作品, 无第三方权利, 视同 CC0 自由使用 | `source-license-ledger.csv` 10 行 |
| 页面标 CC0 但含 Apple Loops | 再分发权存疑, 不推荐交付 | `source-license-ledger.csv` 1 行（未交付） |
| 程序生成 chime / 原厂提示音 | 文档未写再分发条款 | `christmas-assets\README.md` |

**可直接读出的差别**：Pixabay 这族是"免署名但禁止把原曲当素材转售/再分发"，CC BY 3.0 那三条反过来是"允许分发但**必须署名**"。两者不能互相套用。

---

## 7. 缺口、矛盾与 needs_review

### 7.1 逐角色授权文本不准确（文档缺陷，不影响曲目本身）

45 个角色目录只有 15 套授权文本；30 个 SKU 目录是基线角色的整份复制，第一行角色名未改（`gnome_r10` 写 "beard 的背景音乐……"）。`00_说明.txt` 自己已写明这是"旁证"并提醒。
→ 若按"角色 → 授权文本"逐目录举证，会有 30 份文本的角色名对不上；但**曲目内容确实相同**（同曲目角色组见 §2.3）。**needs_review**：是否重新生成 30 份按角色命名的文本。

### 7.2 同一首曲出现两种标题字面

`Jingle Bells`（21 个目录）与 `Jingle Bells - Free Music Archive/Pixabay`（19 个目录）作者同为 brolefilmer，来源页都指向 `christmas-jingle-bells-12255/`。
→ 两种可能性（同一录音的不同标题写法 / 不同发行版本）**无法从文件本身判定**。本批只记录字面，不推定。**needs_review**。

### 7.3 `BGM素材` 的 README 自述已作废，且与盘上内容有出入

`C:\AITOY\BGM素材\README.md` 顶部原文："⚠️ 已结案（2026-09-26 深夜）—— 本文件是'当时的过程记录'，别当配置真源"，并自述"分配表是当时的建议稿，和最终入库的曲目有出入（例：santa 第 3 首实际是 `Merry Christmas (JoyInSound)`）"。
本批核对到的事实出入：README 建议 **bear 第 3 首 = `Merry Christmas (JoyInSound)`**，盘上 bear 的 `来源与许可.txt` 写的是 **`We Wish You A Merry Christmas / NastelBom`**。
→ 以 `来源与许可.txt` 为准（README 自己也是这么说的）。记录差异，不做取舍。

### 7.4 缺 README 的目录

`圣诞组补充\` 与 `万圣组候选\` 只有 `素材清单.csv`，没有 README；说明性文字只在 `BGM素材\README.md` 与 `圣诞小孩候选\README.md`。

### 7.5 17 个 clip 全部恰好 481,114 B

统一 30 s 剪版、固定码率截取。本批**没有验听**，无法确认每条都是"掠前奏 + 淡入淡出"的实际成品（`00_说明.txt` 声称做了）。

### 7.6 `original\` 三个提示音无任何来源声明

厂商、型号、许可均未知。若日后对外交付设备且含这三个提示音，需要另行取证。**needs_review**。

### 7.7 ledger 里 17 条引用的原件目录不在本批范围

`_source-downloads\…`、`_dsp-masters\…` 等路径只出现在 ledger 的 notes 里；这些目录位于 `doll-voice\` 或工程内，**不在本批允许读取范围**，故"原件是否仍在盘"= unknown。`private_backup_status` 已如实写 unknown 或"按 ledger 记录，未校验"。

### 7.8 未能核对官方许可页

Pixabay / ccMixter / OpenGameArt 三个许可页本批均未联网核实，只抄录本地文件的转述。**needs_review**：对外举证前需存档官方页面。

### 7.9 语音族的权利状态只有 README 一句话

见 §5.3。若 45 个角色的 3 语语音要作为"可对外分发的成品"，建议单独做一次生成链取证（本批范围外）。

---

## 8. 必须随交付保留的署名（可直接抄用）

CC BY 3.0 三条，**用即必须署名**。现存文本在 `D:\总\机械狗最终版_实体遥控与网页操控\动作音频\署名与许可说明.md`（7 行，批一已读全文），另在 `selection-confirmed.md` §4 有一张表。

建议在任何外发形态里都附带该文件（样机、U 盘、客户交付包、网页/说明书），三条署名文本为：

1. 左右转 / 打招呼 BGM —— "Reverie (small theme)" by **_ghost**，来源 https://ccmixter.org/files/_ghost/25389 ，许可 CC BY 3.0（http://creativecommons.org/licenses/by/3.0/），已剪辑（截取/循环接缝/增益）。
2. 前后翻 / 左右翻滚 BGM —— "181007 nanoloop Cm7 01" by **Morusque**，来源 https://ccmixter.org/files/Nurykabe/12083 ，许可 CC BY 3.0，已剪辑。
3. 锻炼四段 BGM —— "Spinnin'" by **Alex (AlexBeroza)**，来源 https://ccmixter.org/files/AlexBeroza/32423 ，许可 CC BY 3.0，已剪辑。

> 注意：`语音BGM_交付说明.md` 与 `灯光功能_交付说明.md` 只说明"保留 CC BY 署名"，都没有内嵌完整署名文本；完整文本只在 `署名与许可说明.md`。**外发时不要只给固件。**

Pixabay 族按文件字面**免署名**，`LICENSES.csv` 中 `public_redistribution_status` 列已逐行写明其"不可转售/再分发原曲"的限制。

---

## 9. 与批一的衔接

| 批一结论 | 本批补充 |
|---|---|
| 交付包 BGM 与 `BGM全量_20260928` 哈希同源 | 已补上"授权文本集合也完全相同（15=15）"与逐曲来源页 |
| 动作音频有 CC BY 三条（署名与许可说明.md 7 行） | 已补上 ledger 的 22 条全量（含 2 条下载不完整、1 条风险项、8 条 CC0、10 条本地原创）以及"哪些真进了成品" |
| `christmas-assets` 是设备提示音目录 | 已区分"程序生成 2 条"与"原厂 3 条"，并对未声明的再分发条款记 unknown |
| 45 角色 × 3 语 = 135 套语音 | 本批只根据 README 记"直接制作"，未核生成链 |

---

*本文件仅为只读盘点的记录。所有 `unknown` 都是"文件里没写"，不是"查不到了"。*
