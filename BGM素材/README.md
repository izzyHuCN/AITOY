# BGM 素材总览（2026-09-26）

> ## ⚠️ 已结案（2026-09-26 深夜）—— 本文件是"当时的过程记录"，别当配置真源
> - 下面第 13 行起的**分配表是当时的建议稿**，和最终入库的曲目**有出入**（例：santa 第 3 首实际是 `Merry Christmas (JoyInSound)`，不是表里的 We Wish You A Merry Christmas）。
> - **权威来源**：每个角色最终放了哪 3 首 = `doll-voice\<角色>\bgm\来源与许可.txt`；新角色的 BGM 复用映射 = 交接文档 `ESP-Spot玩偶_交接文档_20260926.md` §7.1。
> - "怎么听"那节是当时请用户拍板用的，**BGM 已全部定稿并真机验证**，不必再走一遍。
> - 新任务（8 个新角色 + BGM 复用）见 `C:\AITOY\下一步任务_新增8角色_提示词.md`。

## 目录

| 文件夹 | 内容 |
|---|---|
| `圣诞小孩候选\` | 第一批 6 首（含 `clip\` 30 秒截取版）——你已挑定 5 首 + Jingle Bells 共用 |
| `圣诞组补充\` | **第二批 6 首**（`clip\` 30 秒截取版）——用来把每个圣诞玩偶从 2 首补到 **3 首** |
| `万圣组候选\` | **万圣组 5 首**（`clip\` 30 秒截取版）——幽灵与南瓜怪用 |
| `候选表_*.csv` | 每批的来源页/直链/时长（下载用） |
| `<各文件夹>\素材清单.csv` | 已下载曲目的来源页、许可、截取窗口 |

## 按你的分配 + 补齐后的完整方案（每个玩偶 3 首）

**圣诞组**

| 玩偶 | 第 1 首（共用） | 第 2 首（你定的） | 第 3 首（我建议，可换） |
|---|---|---|---|
| 圣诞老人 santa | Jingle Bells | Christmas Upbeat | **We Wish You A Merry Christmas**（alex-morgan，经典颂歌） |
| 圣诞小孩 child | Jingle Bells | Kids Christmas - Christmas Background | **Magical Christmas Merry Holiday Bells**（铃铛，童趣） |
| 圣诞小熊 bear | Jingle Bells | Playful Christmas - Kids Optimistic | **Merry Christmas**（JoyInSound，温暖） |
| 圣诞麋鹿 reindeer | Jingle Bells | Christmas - Winter Days (51Sec) | **We Wish You A Merry Christmas**（NastelBom，器乐版） |
| 圣诞鸭子 duck | Jingle Bells | Christmas Magic Story | **Christmas Party Time**（派对感） |

（备选余量：`Merry Christmas`（leberch，101 秒）还没分配，可替换上面任意一首。）

**万圣组**（5 首分给 2 个玩偶，其中 1 首共用）

| 玩偶 | 曲目 |
|---|---|
| 万圣幽灵 pumpkin_pillow | Spooky Halloween（The_Mountain，空灵长版）+ Spooky Halloween Background（BFCMUSIC）+ Halloween（SolarFLEX，恐怖氛围） |
| 南瓜怪 pumpkin_monster | Spooky Halloween（SOULFULJAMTRACKS，搞怪短版）+ Halloween - Halloween Music（Tatamusic）+ Spooky Halloween Background（与幽灵共用） |

## 怎么听（第二批 + 万圣组）

1. 听 `圣诞组补充\clip\` 的 6 个 30 秒文件 → 告诉我第 3 首想给哪个玩偶（或直接说"按你建议的来"）。
2. 听 `万圣组候选\clip\` 的 5 个 30 秒文件 → 告诉我哪 3 首给幽灵、哪 3 首给南瓜怪（可共用）。
3. 截取窗口（每首从第几秒开始）不满意就说，我重切。

## 许可

全部 **Pixabay Content License**：可商用、免署名；**不能把原曲当素材转售/再分发**。逐首来源页见各文件夹的 `素材清单.csv`。

> 备注：Pixabay 对"连续快速点试听"会触发 Cloudflare 风控（我上一次被拦了一次，等了会儿换查询词才过）。
> 取曲脚本 `doll-voice\fetch-bgm.ps1` 已固定只允许 `cdn.pixabay.com`，并带 Referer 下载。
