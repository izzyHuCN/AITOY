# 方案一（离线款）· 西语版 本地语音音频包

> 一个角色一个文件夹，每套 **16 段**：1 段开机问候 + 1 段唤醒应答 + 14 段触摸反馈。
> 全部是可直接量产的原件，文件名**不要改**——固件按文件名取音频。

## 关于「唤醒词」：它是文字，不是音频

设备端唤醒词是写进资源包的**文本命令**，由片上 MultiNet 模型识别，**没有唤醒词音频文件**。
每个角色文件夹里的 `wake.ogg` 是**被唤醒之后娃娃立刻说的那一句**（应答），不是唤醒词本身。

| 角色 | 名称(该语言) | 唤醒词（设备端注册文本） | 语音段数 | BGM 首数 | 总时长 |
|---|---|---|---|---|---|
| 圣诞老人 | Papá Noel | `santa claus` | 16 | 3 | 147.2 秒 |
| 圣诞小孩 | Niño de Navidad | `christmas kid` | 16 | 3 | 148.4 秒 |
| 圣诞小熊 | Osito de Navidad | `christmas bear` | 16 | 3 | 153.7 秒 |
| 圣诞麋鹿 | Reno de Navidad | `christmas deer` | 16 | 3 | 141.9 秒 |
| 圣诞鸭子 | Patito de Navidad | `christmas duck` | 16 | 3 | 140.7 秒 |
| 万圣幽灵 | Fantasma de Halloween | `halloween ghost` | 16 | 3 | 188.4 秒 |
| 南瓜怪 | Monstruo Calabaza | `pumpkin monster` | 16 | 3 | 154.6 秒 |
| 圣诞精灵 | Elfo de Navidad | `christmas elf` | 16 | 3 | 151.6 秒 |
| 圣诞帽子 | Gorro de Navidad | `santa hat` | 16 | 3 | 148.1 秒 |
| 圣诞雪人 | Muñeco de Nieve | `snowman` | 16 | 3 | 161.5 秒 |
| 圣诞兔子 | Conejo de Navidad | `rabbit` | 16 | 3 | 146.3 秒 |
| 圣诞饼干 | Galleta de Navidad | `cookie` | 16 | 3 | 150.0 秒 |
| 骷髅怪 | Esqueleto | `skeleton` | 16 | 3 | 154.1 秒 |
| 圣诞树 | Árbol de Navidad | `christmas tree` | 16 | 3 | 160.6 秒 |
| 圣诞胡须 | Barba de Navidad | `christmas beard` | 16 | 3 | 150.8 秒 |
| 圣诞老人·立式摆件 | Papá Noel · De Pie | `santa claus` | 16 | 3 | 151.5 秒 |
| 圣诞精灵·悬挂款 | Elfo de Navidad · Colgante | `christmas elf` | 16 | 3 | 154.5 秒 |
| 圣诞麋鹿·毛绒款 | Reno de Navidad · Peluche | `christmas deer` | 16 | 3 | 146.7 秒 |
| 圣诞小熊·泰迪款 | Osito de Navidad · Teddy | `christmas bear` | 16 | 3 | 159.3 秒 |
| 圣诞树·锥形款 | Árbol de Navidad · Cono | `christmas tree` | 16 | 3 | 171.5 秒 |
| 圣诞精灵·长腿款 | Elfo de Navidad · Piernas Largas | `christmas elf` | 16 | 3 | 155.5 秒 |
| 圣诞雪人·发光款 | Muñeco de Nieve · Luminoso | `snowman` | 16 | 3 | 161.3 秒 |
| 圣诞胡须·挂件款 | Barba de Navidad · Colgante | `christmas beard` | 16 | 3 | 155.6 秒 |
| 圣诞胡须·白胡挂饰款 | Barba de Navidad · Barba Blanca | `christmas beard` | 16 | 3 | 153.8 秒 |
| 圣诞胡须·黄光锥款 | Barba de Navidad · Cono Amarillo | `christmas beard` | 16 | 3 | 151.1 秒 |
| 圣诞树·带腿款 | Árbol de Navidad · Con Piernas | `christmas tree` | 16 | 3 | 165.0 秒 |
| 圣诞雪人·挂件款 | Muñeco de Nieve · Colgante | `snowman` | 16 | 3 | 159.9 秒 |
| 南瓜怪·抱枕款 | Monstruo Calabaza · Cojín | `pumpkin monster` | 16 | 3 | 159.8 秒 |
| 骷髅怪·抱枕款 | Esqueleto · Cojín | `skeleton` | 16 | 3 | 156.5 秒 |
| 圣诞饼干·姜饼人款 | Galleta de Navidad · Hombre de Jengibre | `cookie` | 16 | 3 | 156.6 秒 |
| 圣诞兔子·发光款 | Conejo de Navidad · Luminoso | `rabbit` | 16 | 3 | 149.2 秒 |
| 圣诞老人·雪橇款 | Papá Noel · Trineo | `santa claus` | 16 | 3 | 150.0 秒 |
| 圣诞雪人·球状发光款 | Muñeco de Nieve · Bola Luminosa | `snowman` | 16 | 3 | 164.3 秒 |
| 圣诞胡须·发光挂饰款 | Barba de Navidad · Adorno Luminoso | `christmas beard` | 16 | 3 | 154.2 秒 |
| 圣诞帽子·发光挂饰款 | Gorro de Navidad · Adorno Luminoso | `santa hat` | 16 | 3 | 152.8 秒 |
| 圣诞老人·电动扭动款 | Papá Noel · Bailarín | `santa claus` | 16 | 3 | 148.1 秒 |
| 圣诞小矮人 | Gnomo de Navidad | `christmas gnome` | 16 | 3 | 165.5 秒 |
| 圣诞老鼠 | Ratón de Navidad | `christmas mouse` | 16 | 3 | 157.5 秒 |
| 圣诞袋鼠 | Canguro de Navidad | `christmas kangaroo` | 16 | 3 | 158.0 秒 |
| 圣诞精灵·老人版 | Elfo Anciano de Navidad | `christmas elf elder` | 16 | 3 | 151.5 秒 |
| 圣诞小矮人·姜饼款 | Gnomo de Navidad · Galleta | `christmas gnome` | 16 | 3 | 166.5 秒 |
| 圣诞小矮人·点纹尖帽款 | Gnomo de Navidad · Gorro Punteado | `christmas gnome` | 16 | 3 | 166.7 秒 |
| 圣诞小矮人·挂件款 | Gnomo de Navidad · Colgante | `christmas gnome` | 16 | 3 | 164.2 秒 |
| 圣诞小矮人·毛衣挂饰款 | Gnomo de Navidad · Suéter | `christmas gnome` | 16 | 3 | 168.9 秒 |
| 圣诞小矮人·黄光锥款 | Gnomo de Navidad · Cono Amarillo | `christmas gnome` | 16 | 3 | 168.3 秒 |

- 西语版唤醒词走 **英语 MultiNet 模型** → 娃娃必须烧**英文唤醒固件**（中文固件识别不了）。
- 西语没有 MultiNet 模型，故西语套沿用英文唤醒词（见上表）。

## 音频规格（量产口径）

| 项 | 值 |
|---|---|
| 容器/编码 | **Opus in OGG** |
| 声道 | 单声道 |
| 原始采样率 | **16 kHz**（Opus 解码端按 48 kHz 输出） |
| 帧长 | 60 ms |
| 响度 | 约 −18 LUFS（与其他本地音一致） |
| 单段时长 | 约 3~5.5 秒 |

## 触摸点对应关系

| 触摸部位 | 板级引脚 | 音频文件 |
|---|---|---|
| 鼻子 | IO3 | `nose_1.ogg`（点触）、`nose_long.ogg`（长按） |
| 帽子 | IO9 | `hat_1.ogg` |
| 肚子 | IO13 | `belly_1.ogg` ~ `belly_4.ogg`（**4 条轮换**，避免重复感） |
| 脖子 | IO14 | `neck_1.ogg` |
| **音乐（第 5 个点）** | **IO7**（需要另接一个触摸点） | `bgm\bgm_1.ogg` ~ `bgm_3.ogg`（**随机播放，不连播同一首**；该点只放音乐，不说台词） |

> 说明：`hand_1/2`、`foot_1/2`、`head_1/2` 这 6 条（手/脚/头 各 2 条）**暂时没有对应的独立触摸引脚**，先按音频一并交付，供选型/后续映射使用；接线方案定下来后直接补到上表即可，音频文件名不用改。

## 背景音乐（bgm\）

- 每个角色 3 首、每首 30 秒（掠前奏、带淡入淡出），**音乐不分语言**：中/英/西三份包里的 bgm\ 是同一套。
- 规格：Opus/OGG、**48 kHz 单声道、64 kbps**、响度 −22 LUFS（比人声低 4 dB，避免音乐压过台词）。
- 来源：Pixabay（**Pixabay Content License：可商用、免署名**，不可把原曲当素材转售或再分发）；逐首来源与作者见 `bgm\来源与许可.txt`。

## 逐条台词

见同目录 `音频清单.csv`（Excel 可直接打开，含台词、时长、大小）。

## 合计

- 角色 45 个 ×（16 段语音 + 各角色 `bgm\` 里 3 首音乐）= **855 个音频文件**，总时长 7,042.7 秒，共 18.8 MB。
- 各角色 `mp3/` 子目录是**仅供试听/转发**的 MP3 副本（855 个）；固件请用 .ogg 原件。

---

生成：`doll-voice\make-delivery-audio.ps1 -Lang es -Mp3`（源素材 `doll-voice\<角色>\es\`）