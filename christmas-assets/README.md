# christmas-assets · 设备端音效与验收材料

> 这个目录原来放"圣诞个性化"的素材（设备 UI 提示音 + 人设/知识库文本）。
> **2026-09-26 清理**：角色语音与音效已全部走 `doll-voice\` 的体系，
> 旧 Windows-SAPI 语音链路（`tts_santa.ps1`、`optional-voice\`、`text\`、`make-ogg.bat`、
> `verify_christmas_sounds.py`）已归档到 `C:\AITOY\_archive\旧SAPI语音链路\`。

## 还在用的

| 路径 | 作用 |
|---|---|
| `apply-voice.bat` | 切换**设备 UI 提示音**（不是角色语音）：`chime`（雪橇铃 + 开机《铃儿响叮当》，当前装的）/ `stock`（原厂）。旧 `santa` 人声模式已下线 |
| `ogg\` | chime 音效源（`popup.ogg` / `success.ogg`），程序生成，无语音 |
| `original\` | 原厂三个提示音（`stock` 的还原源） |
| `check_ogg_structure.py` | OggS/OpusHead/60ms 帧校验器 —— **`doll-voice\verify-packs.ps1` 在用**（2026-09-28 起要校验 **2160 条**，按批 ≤100 调用，避免撞 Windows 命令行长度上限） |
| `小智控制台_21智能体操作单.md` | 小智官方线（**仅演示**）的配置操作单 —— **只覆盖 21 套时代的做法**；自建线现在有 **135 个 `ag_<角色>_<语言>` 智能体**（见交接文档 v3 §4.5） |
| `captures\` | 真机验收证据（串口日志 / 验收卡 / 烧录日志）；`doll-test-21.ps1` 会往这里写 |
| `cloud-sweep-*.csv` | 云端一致性报表（`tools\loadtest\sweep_variants.ps1` 产出）：**`cloud-sweep-45-final-20260928.csv`（45 套收口）**、**`cloud-sweep-sku90-{zh,en,es}.csv`（本轮新 90 槽 = 30+30+30 全 PASS）**、各语言分批报表 |
| `consistency-20260928.csv` | **135 槽逐槽对账**报表（`tools\check-consistency.ps1`：唤醒词/音色/语速/变调/配方/资源包 → 全部一致） |
| `cloud-persona-audit-{zh,en,es}.csv`（+ `-zh-recheck`） | 云端人设审计（智能体 `system_prompt` 与本机 `persona.txt` 是否一致） |
| `audio-size-45-20260928.csv` | 45 角色体积实测（语音 16 条 **116.5~290.8 KB/套**、BGM 3 首 **90.019 s/角色**）；更全的逐条表在 `硬件选型_音频清单_20260928.xlsx` |
| `test-results-*.csv` | 逐套真机验收结果（`doll-test-21.ps1` 产出）。现有两份是 **21 套时代**的；135 套的逐套结果待跑（脚本已按 135 套清单工作） |

## 归到别处的

- 角色触摸语音包 / 人设 / 唤醒词 / **BGM** → `C:\AITOY\doll-voice\`（见其 `README.md`）
- **135 套验收清单** → `C:\AITOY\135套验收清单.md`（`doll-voice\make-checklist.ps1` 生成；
  **原名 `21套验收清单.md`，2026-09-28 改名**；套数从 21 增到 135（新增 114 套），名字里的"21"已不成立）
- 历史文档（老交接文档、圣诞个性化说明、旧知识库等）→ `C:\AITOY\_archive\老文档\`
- **chime 铃声的生成链**（`make_christmas_sounds.py` + `make-ogg.bat` + 旧 SAPI 人声）
  → `C:\AITOY\_archive\旧SAPI语音链路\`。现在的 `ogg\` 里的铃声是当时生成的成品；
  要**改铃声**才需要把这两个脚本取回来（`wav\` 目录已删，脚本会重新生成）。

> ⚠️ **不要**再从别处往设备里塞语音：角色声音只有一条生产线（`doll-voice\`），
> 混入其他来源会立刻听出"两副嗓子"（设备 UI 提示音除外，那是另一套，见 `apply-voice.bat`）。
