# BGM 触摸全部失效 —— 根因确认与修复计划

## 一、根因（已用证据锁定，与"文件大小/引脚不存在/烧错"都无关）

**`CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL` 从来没有落进任何配置文件** → C 预处理器把未定义标识符当 **0** → `#if TOUCH_PAD_BGM_CHANNEL > 0` 走 `#else` 分支（"BGM 通道禁用"）→ **第 5 个触摸点在编译期就被删掉了，从未注册**。

三条实证：

| 证据 | 结果 |
|---|---|
| 6 个配置文件（`sdkconfig`、`sdkconfig.en`、`sdkconfig.console`、`sdkconfig.console-en`、`sdkconfig.defaults`、`sdkconfig.defaults.esp32s3`）grep `CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL` | **全都没有** |
| 已烧固件二进制里的字符串 | 有 `bgm pad disabled, threshold`（**禁用分支**的日志），**没有** `bgm=IO%d`（启用分支） |
| 22:17 的 prep 日志 | `[1/4] 固件已刷：console-en` + `[2/4] 资源包已写入` → 固件与包**都烧了**；包内审计 `clips: 13`（10 语音 + 3 BGM）✓ |

**为什么会这样（机制）**：我只改了 `main/Kconfig.projbuild`，但 **已存在的 sdkconfig 不会自动补进新增的 Kconfig 符号**；而固件对"通道=0"的处理是**静默降级**（只打一条 INFO），所以编译、烧录、唤醒、触摸、对话全都正常，只有 BGM 悄悄失效。

**另外两个已排除/待验证的点**：
- 48 kHz 播放路径**代码上支持**（`PlaySound` 会读 OpusHead 的采样率 → 重建解码器 → `Resampling audio from 48000 to 16000`），但**必须实机验证**（§9.3 一直标注的风险）。
- 触摸读数工具 `simple_touch`（菜单 14）只含 IO3/9/13/14，**没有 IO7** → 若新点灵敏度要标定，它现在帮不上。

## 二、修复步骤

### 阶段 A（我改，改完给你判据）
1. **`sdkconfig.defaults.esp32s3` 加** `CONFIG_ESP_SPOT_BGM_TOUCH_CHANNEL=7`（以后新变体自动继承）。
2. **四个 sdkconfig 各显式加这一行**（已存在的配置文件必须手写）。
3. **加防复发保护**：`config.h` 里对未定义符号直接 `#error`（"0=显式禁用"仍可编译，但"忘了配置"会**编不过**，不再静默降级）；顺手把禁用分支的日志从 INFO 提到 **WARNING**。
4. **重编 console 两个变体** → 判据：二进制里**出现 `bgm=IO%d`**、**不再出现 `bgm pad disabled`**，且编译 0 错（启用分支是第一次真正被编译）。
5. **重烧固件 + 重烧资源包**（烧固件会覆盖资源分区，老规矩）→ 串口启动判据：
   `touch pads ready: nose=IO3 hat=IO9 belly=IO13 neck=IO14 bgm=IO7`

### 阶段 B（你摸板子，我按串口日志判）
6. 摸 IO7，串口应出现 `touch: bgm pad` → 随后 `play bgm_N.ogg (N bytes)`；听到 3 首随机、不连播同一首。
   三种分支我都能定位：
   - **完全没有日志** → 接线/阈值问题 → 我给 `simple_touch` 加上通道 7，用它读原始值标定（必要时给新点单独一个阈值常量）。
   - **有 `touch: bgm pad` 但没有 play** → 包内文件名/查找问题（判据：启动日志 `voice pack: 3 bgm track(s) present`）。
   - **有 play 但没声音/跑调** → 48 kHz 解码/输出问题 → 把 BGM 降到 **24 kHz/32 kbps** 重做（脚本已就绪，1 分钟）。
7. 回归：四个老触摸点各摸 2 次，确认没被改坏。

### 阶段 C（防复发，顺手做掉）
8. 文档记这条坑（"新增 Kconfig 符号必须写进既有 sdkconfig"）并更新 §12 的修复记录。
9. 在准备流程里加**预检**：编完 grep 一下二进制，没有 `bgm=IO` 就报错停下——避免"静默降级"再骗过验收。

## 三、给硬件的一句话

这次和板子、线、喇叭都无关：是**软件的配置没落地导致编译期把第 5 个点删了**。修完（阶段 A）之后如果摸它仍无日志，才轮到接线/阈值那条分支，我会用读数工具帮你标定。