# 方案一（离线款）· 英文版 本地语音音频包

> 一个角色一个文件夹，每套 **16 段**：1 段开机问候 + 1 段唤醒应答 + 14 段触摸反馈。
> 全部是可直接量产的原件，文件名**不要改**——固件按文件名取音频。

## 关于「唤醒词」：它是文字，不是音频

设备端唤醒词是写进资源包的**文本命令**，由片上 MultiNet 模型识别，**没有唤醒词音频文件**。
每个角色文件夹里的 `wake.ogg` 是**被唤醒之后娃娃立刻说的那一句**（应答），不是唤醒词本身。

| 角色 | 名称(该语言) | 唤醒词（设备端注册文本） | 语音段数 | BGM 首数 | 总时长 |
|---|---|---|---|---|---|
| 圣诞老人 | Santa Claus | `santa claus` | 16 | 3 | 155.0 秒 |
| 圣诞小孩 | Christmas Kid | `christmas kid` | 16 | 3 | 152.4 秒 |
| 圣诞小熊 | Christmas Bear | `christmas bear` | 16 | 3 | 152.4 秒 |
| 圣诞麋鹿 | Christmas Reindeer | `christmas deer` | 16 | 3 | 143.1 秒 |
| 圣诞鸭子 | Christmas Duck | `christmas duck` | 16 | 3 | 164.5 秒 |
| 万圣幽灵 | Halloween Ghost | `halloween ghost` | 16 | 3 | 199.7 秒 |
| 南瓜怪 | Pumpkin Monster | `pumpkin monster` | 16 | 3 | 178.7 秒 |
| 圣诞精灵 | Christmas Elf | `christmas elf` | 16 | 3 | 144.4 秒 |
| 圣诞帽子 | Christmas Hat | `santa hat` | 16 | 3 | 146.9 秒 |
| 圣诞雪人 | Christmas Snowman | `snowman` | 16 | 3 | 154.1 秒 |
| 圣诞兔子 | Christmas Rabbit | `rabbit` | 16 | 3 | 138.1 秒 |
| 圣诞饼干 | Christmas Cookie | `cookie` | 16 | 3 | 144.6 秒 |
| 骷髅怪 | Skeleton | `skeleton` | 16 | 3 | 174.8 秒 |
| 圣诞树 | Christmas Tree | `christmas tree` | 16 | 3 | 165.5 秒 |
| 圣诞胡须 | Christmas Beard | `christmas beard` | 16 | 3 | 148.5 秒 |
| 圣诞老人·立式摆件 | Santa Claus · Standing | `santa claus` | 16 | 3 | 165.9 秒 |
| 圣诞精灵·悬挂款 | Christmas Elf · Hanging | `christmas elf` | 16 | 3 | 146.0 秒 |
| 圣诞麋鹿·毛绒款 | Christmas Reindeer · Plush | `christmas deer` | 16 | 3 | 148.1 秒 |
| 圣诞小熊·泰迪款 | Christmas Bear · Teddy | `christmas bear` | 16 | 3 | 152.8 秒 |
| 圣诞树·锥形款 | Christmas Tree · Cone | `christmas tree` | 16 | 3 | 175.5 秒 |
| 圣诞精灵·长腿款 | Christmas Elf · Long Legs | `christmas elf` | 16 | 3 | 147.3 秒 |
| 圣诞雪人·发光款 | Christmas Snowman · Glow | `snowman` | 16 | 3 | 156.6 秒 |
| 圣诞胡须·挂件款 | Christmas Beard · Hanging | `christmas beard` | 16 | 3 | 158.2 秒 |
| 圣诞胡须·白胡挂饰款 | Christmas Beard · White Beard | `christmas beard` | 16 | 3 | 154.4 秒 |
| 圣诞胡须·黄光锥款 | Christmas Beard · Yellow Glow | `christmas beard` | 16 | 3 | 158.8 秒 |
| 圣诞树·带腿款 | Christmas Tree · With Legs | `christmas tree` | 16 | 3 | 173.2 秒 |
| 圣诞雪人·挂件款 | Christmas Snowman · Hanging | `snowman` | 16 | 3 | 151.4 秒 |
| 南瓜怪·抱枕款 | Pumpkin Monster · Pillow | `pumpkin monster` | 16 | 3 | 181.3 秒 |
| 骷髅怪·抱枕款 | Skeleton · Pillow | `skeleton` | 16 | 3 | 168.7 秒 |
| 圣诞饼干·姜饼人款 | Christmas Cookie · Gingerbread Man | `cookie` | 16 | 3 | 146.2 秒 |
| 圣诞兔子·发光款 | Christmas Rabbit · Glow | `rabbit` | 16 | 3 | 138.9 秒 |
| 圣诞老人·雪橇款 | Santa Claus · Sleigh | `santa claus` | 16 | 3 | 159.1 秒 |
| 圣诞雪人·球状发光款 | Christmas Snowman · Glow Ball | `snowman` | 16 | 3 | 151.3 秒 |
| 圣诞胡须·发光挂饰款 | Christmas Beard · Glow Ornament | `christmas beard` | 16 | 3 | 157.5 秒 |
| 圣诞帽子·发光挂饰款 | Christmas Hat · Glow Ornament | `santa hat` | 16 | 3 | 150.4 秒 |
| 圣诞老人·电动扭动款 | Santa Claus · Dancing | `santa claus` | 16 | 3 | 163.3 秒 |
| 圣诞小矮人 | Christmas Gnome | `christmas gnome` | 16 | 3 | 169.4 秒 |
| 圣诞老鼠 | Christmas Mouse | `christmas mouse` | 16 | 3 | 143.9 秒 |
| 圣诞袋鼠 | Christmas Kangaroo | `christmas kangaroo` | 16 | 3 | 144.1 秒 |
| 圣诞精灵·老人版 | Christmas Elf Elder | `christmas elf elder` | 16 | 3 | 161.9 秒 |
| 圣诞小矮人·姜饼款 | Christmas Gnome · Gingerbread | `christmas gnome` | 16 | 3 | 170.9 秒 |
| 圣诞小矮人·点纹尖帽款 | Christmas Gnome · Dotted Hat | `christmas gnome` | 16 | 3 | 171.3 秒 |
| 圣诞小矮人·挂件款 | Christmas Gnome · Hanging | `christmas gnome` | 16 | 3 | 169.1 秒 |
| 圣诞小矮人·毛衣挂饰款 | Christmas Gnome · Sweater | `christmas gnome` | 16 | 3 | 167.3 秒 |
| 圣诞小矮人·黄光锥款 | Christmas Gnome · Yellow Glow | `christmas gnome` | 16 | 3 | 170.4 秒 |

- 英文版唤醒词走 **英语 MultiNet 模型** → 娃娃必须烧**英文唤醒固件**（中文固件识别不了）。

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

- 角色 45 个 ×（16 段语音 + 各角色 `bgm\` 里 3 首音乐）= **855 个音频文件**，总时长 7,136.4 秒，共 19.2 MB。
- 各角色 `mp3/` 子目录是**仅供试听/转发**的 MP3 副本（855 个）；固件请用 .ogg 原件。

---

生成：`doll-voice\make-delivery-audio.ps1 -Lang en -Mp3`（源素材 `doll-voice\<角色>\en\`）