# 圣诞小孩 · 背景音乐候选（打样角色）

> ## ⚠️ 已结案（2026-09-26 深夜）—— 本文件只作历史记录，别照它开工
> - 下面"要你拍板的三件事"与"下一步"**都已经做完了**：7 个角色的 BGM 已定稿（Pixabay、16 kHz/24 kbps/−22 LUFS）、已打进 21 个资源包、已在真机验证（摸第 5 个触摸点 IO7 随机播）。
> - 第一段说的"你给的参考是儿童合唱的 Jingle Bells / Silent Night"来自一份**用户已声明作废**的 txt；**不要**按它去改现有 BGM。
> - 新的任务（8 个新角色 + BGM 复用）见 `C:\AITOY\下一步任务_新增8角色_提示词.md`；BGM 复用映射见交接文档 §7.1。

> 为什么先做圣诞小孩：它是"必须我来选曲"的角色里需求最明确的（你给的参考是儿童合唱的
> Jingle Bells / Silent Night），音乐风格一旦定下来，其余 6 个角色照同一套流程走就行。
> 音乐**不分语言**，所以这一份定稿后，中/英/西三套共用。

## 怎么听

1. **先听 `clip\` 里的 6 个 30 秒文件**（双击即可）—— 那才是将来娃娃真正会放的形态：
   掠过了前奏、带淡入淡出、响度对齐到 −18 LUFS。
2. 想听整首判断风格，听根目录里的完整版（`*.mp3`，只用于评估，**不会进资源包**）。
3. 对照 `素材清单.csv` 看来源页与截取窗口（每首截取自第几秒）。

## 要你拍板的三件事

1. **选哪 2~3 首**（§9 要求每个玩偶 2~3 首，触摸时随机播放）。
2. **截取窗口合不合适**：默认是"跳过前奏、从时长的 12%（最多 15 秒）处取 30 秒"。
   觉得某首应该从更早/更晚开始，直接告诉我"第 3 首从第 40 秒开始"即可（我重生成，几十秒）。
3. **风格对不对**：如果你想要的是"儿童合唱"那种真实人声（而不是器乐），
   说一声——器乐版的可商用库好找，童声合唱版在无版权库里很稀缺，我会把能找的都给你试听。

## 来源与许可（§9.1 的硬要求）

| # | 标题 | 作者 | 许可 |
|---|---|---|---|
| 1 | Kids Christmas - Christmas Background | The_Mountain | Pixabay Content License |
| 2 | Playful Christmas - Holiday Classical Kids Optimistic | Sonican | Pixabay Content License |
| 3 | Jingle Bells | brolefilmer | Pixabay Content License |
| 4 | Christmas Upbeat (Happy New Year Background) | DELOSound | Pixabay Content License |
| 5 | Christmas Magic Story | ZhenyaVegasMusic | Pixabay Content License |
| 6 | Christmas - Winter Days (51Sec) | tape-echo | Pixabay Content License |

**Pixabay Content License** = 可商用、免署名（[许可摘要](https://pixabay.com/service/license-summary/)）；
唯一限制是不能把原曲当素材转售/再分发。来源页在 `素材清单.csv` 里，逐首可核。

> 说明：B 站那几条参考链接**只用来确定"哪首歌、什么感觉"**，没有下载它们（版权红线，见 §9.2）。

## 下一步（你定稿之后我来做）

1. 把选中的曲目转成 `doll-voice\圣诞小孩\bgm\bgm_1..3.ogg`（先试 48 kHz，实机验证不发闷）；
2. 改 `build-pack.ps1` 把 `bgm\` 打进资源包（现在 `--extra_files` 只吃一个目录）；
3. 固件 `doll_voice.cc` 加"探测 bgm_1..3 → 按概率随机挑一首 → 不连播同一首"，
   触摸入口（`esp_spot_board_push.cc`）改走新入口；**没有 bgm 时行为完全退回现状**；
4. 淡入淡出：打样先用**文件内烘焙**（就是你现在听到的），实机若觉得"切歌生硬"再加运行时斜坡；
5. 烧包 → 真机摸 4 个触摸点各 3 次 → 你拍板 → 铺开其余 6 个角色。
