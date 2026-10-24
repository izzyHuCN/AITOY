# selection-confirmed.md —— 第二轮：用户已确认项 / 已制作成品 / 待选择项

生成日期：2026-10-14 ｜ 依据：用户 m00517 指定的 BGM 映射 + 用户 m00837 的音色定稿（R1 原音）。本条覆盖 **BGM 成品**与**全套中英语音**两部分。

**一句话状态**

- **BGM：用户已明确选定并已制作成品** —— `bgm/shared/` 共 **17 条 WAV 母版**（11 项选定映射 + 3 条备选/变体 + 3 条系统提示音）。
- **语音音色：已定稿为第二轮 R1-boy-spark 的原音（raw）** —— 中英一律不用机械效果版；旧音色 A/B/C/X 全部淘汰、不沿用。
- **全套中英语音：已生成 122 条**（61 条台词 × 中英两版），位于 `voice/zh/` 与 `voice/en/`，索引 `voice/index.csv`；总览试听页 `audition-full.html`（139 播放器，按动作对照中英）。详见 `README.md` 第 3.3 节。
- 未指定的动作 BGM 一律标「待选择」，不写入成品、不擅自当成已选。

---

## 1. 你确认的映射 → 成品对照（逐个对账）

| 动作 / 用途 | 你的选择 | 试听文件（对账用） | 已制作成品 | 许可 | 状态 |
|---|---|---|---|---|---|
| 前进、后退共用 | **A2 主选**；A1 备选 | `bgm-audition/A2-walk-crystal-cave.mp3` | `bgm/shared/bgm_walk_loop.wav`（47.000s 循环） | CC0 1.0 | 已制作；A1 备选另存 `bgm_walk_loop_alt-A1.wav`（16.000s 循环） |
| 左转、右转共用 | **C2** | `bgm-audition/C2-greet-reverie.mp3` | `bgm/shared/bgm_turn_loop.wav`（37.600s 循环） | CC BY 3.0 · 必须署名 _ghost | 已制作 |
| 前翻、后翻共用 | **B2** | `bgm-audition/B2-turn-nanoloop-cm7.mp3` | `bgm/shared/bgm_roll_loop.wav`（3.852s 循环）＋ `bgm_roll_oneshot.wav`（单发版，150ms 尾淡出） | CC BY 3.0 · 必须署名 Morusque | 已制作（两版都给，按播放器能力选） |
| 倒立 | **D2，取前 7 秒** | `bgm-audition/D2-trick-cyber-flip.mp3`（DSP 母版 `bgm-audition/_dsp-masters/D2-trick-cyber-flip.wav`） | `bgm/shared/bgm_handstand_7s.wav`（**7.000s** 单发） | CC0（本地原创，视同 CC0） | 已制作；另有 7 秒循环版 `bgm_handstand_7s_loop.wav` 作超时兜底 |
| 运动 / 锻炼组合 | **D3**（**不用 E1/E2**） | `bgm-audition/D3-alt-spinnin.mp3` | 4 段：`bgm_exercise_prep_loop.wav`（13.000s）→ `bgm_exercise_body_loop.wav`（16.000s）→ `bgm_exercise_peak_loop.wav`（16.000s）→ `bgm_exercise_finish.wav`（9.402s） | CC BY 3.0 · 必须署名 Alex (AlexBeroza) | 已制作（按源码阶段衔接，不按推测秒数切） |
| 舞蹈 | **B1** | `bgm-audition/B1-turn-quick-dash.mp3` | `bgm/shared/bgm_dance_reserved_loop.wav`（6.400s 循环） | CC0（本地原创，视同 CC0） | **预留槽位**：当前可执行动作表无独立舞蹈，未接任何动作 |
| 蛙跳 | **F5** | `bgm-audition/F5-frog-hop-bounce.mp3` | `bgm/shared/bgm_frogJump_loop.wav`（3.478s 循环） | CC0（本地原创，视同 CC0） | 已制作 |
| 撒尿 | **F4** | `bgm-audition/F4-pee-playful-trickle.mp3` | `bgm/shared/bgm_pee_loop.wav`（2.000s 循环） | CC0（本地原创，视同 CC0） | 已制作 |
| 完成 | **F1 保留** | `bgm-audition/F1-cue-complete.mp3` | `bgm/shared/bgm_complete.wav`（1.600s 单发） | CC0（本地原创，视同 CC0） | 已制作 |
| 取消 / 停止 | **F2 保留** | `bgm-audition/F2-cue-cancel.mp3` | `bgm/shared/bgm_cancel.wav`（1.600s 单发） | CC0（本地原创，视同 CC0） | 已制作 |
| 故障 | **F3 保留** | `bgm-audition/F3-cue-fault.mp3` | `bgm/shared/bgm_fault.wav`（1.600s 单发） | CC0（本地原创，视同 CC0） | 已制作 |

**DSP 母版编号 ≠ 试听编号**（你提醒过，已逐条核对绑定关系）：`F2a-cue-complete.wav` = 试听 `F1-cue-complete.mp3`；`F2b-cue-cancel.wav` = 试听 `F2-cue-cancel.mp3`；`F2c-cue-fault.wav` = 试听 `F3-cue-fault.mp3`；`G1-pee-playful-trickle.wav` = 试听 `F4-pee-playful-trickle.mp3`；`G2-frog-hop-bounce.wav` = 试听 `F5-frog-hop-bounce.mp3`；`B1-turn-quick-dash.wav` = 试听 `B1-turn-quick-dash.mp3`。绑定关系写在 `scripts/bgm-final-spec.json` 的每一条渲染规格里，可复核。

## 2. 制作细节与必须如实说明的偏差

1. **倒立取 7 秒**：`bgm_handstand_7s.wav` 总长正好 7.000s —— 30ms 淡入 + 120ms 淡出**都包含在这 7 秒内**（不是 7 秒之外再加尾巴）。要换截取位置（例如从 3 秒处起）说一声就改。
2. **D3 响度与失真**：源 D3 是整批里最响的（LUFS-I -8.3、峰值 0.0 dBFS）。四段成品已做线性增益衰减（prep **-9.38 dB**、body **-11.84 dB**、peak **-12.27 dB**、finish **-2.49 dB**），衰减后削波采样 = 0。
   **但要如实说明**：源 D3 里有 **17 个满刻度样本**（单样本瞬时触顶，占全部采样帧 0.000%，不是整段削顶）。**降低增益不能"修复"已经存在的失真**，它只是不再显眼；这一点没有用任何措辞掩盖。
3. **B2 前后翻**：动作是否完成由源码事件（`isFinished()` → `phase()=DONE`）触发，**没有用"循环几次算完成"来推断**；`bgm_roll_loop.wav` 循环母版与 `bgm_roll_oneshot.wav` 单发版都提供了，播放端按能力选。
4. **D3 分段不按推测秒数**：`bgm_exercise_prep_loop.wav` 对应开场 `EXERCISE intro=ARM_1080` 与 step0 WARMUP；主体段对应 step1–7；收尾段对应 step8–9；`phase()=DONE` 才播 `bgm_exercise_finish.wav` 与 `bgm_complete.wav`。动作速度可调（档位 0.7/1.0/1.3，范围 0.4–3），所以**任何"总时长"都只是参考，不是实机固定值**。
5. **提示音是一次短提示**：F1/F2/F3 都是 1.600s 单发，没有强做循环；停止/取消/故障的淡出都是 **30ms「立即收住」**，故障音为中性下行警示，**绝不用成功语气**掩盖动作未完成。
6. **未选素材**：E1（the-field-of-dreams）、E2 系列没有进入任何成品；E1 在本轮完全未使用。
7. **BGM 与语音没有永久混音**：分开交付，播放端各自控音量、各自可打断（这是你第一轮就定下的要求）。

## 3. 待选择项（未指定，映射表里标 pending）

| 动作 / 用途 | 映射表槽位 | 建议（未定稿，等你确认） |
|---|---|---|
| 左右翻滚（rollLeft / rollRight） | `bgm_pending_roll` | 可复用 C2（`bgm_turn_loop.wav`）或 B1 舞蹈素材，不新增音乐 |
| 打招呼 / 挥爪（greet） | `bgm_pending_greet` | 可复用 C2 的短动机 |
| 复位站立（resetOnly） | `bgm_pending_reset` | 可复用完成音 F1 的柔性版本 |
| 开机提示（sys_boot） | `bgm_pending_boot` | 同上，复用而非新做 |

这四项**不影响已完成项的剪辑**，你显式指定前不会写入成品，也不会在映射表里冒充已选。

## 4. 署名义务（CC BY 3.0，用即必须署名）

| 曲名 | 作者 | 许可 | 来源 | 用在哪 |
|---|---|---|---|---|
| Reverie (small theme) | _ghost | CC BY 3.0 | https://ccmixter.org/files/_ghost/25389 | 左转 / 右转 |
| 181007 nanoloop Cm7 01 | Morusque | CC BY 3.0 | https://ccmixter.org/files/Nurykabe/12083 | 前翻 / 后翻 |
| Spinnin' | Alex (AlexBeroza) | CC BY 3.0 | https://ccmixter.org/files/AlexBeroza/32423 | 锻炼组合四段 |

其余素材为 CC0 或用本地 DSP 原创（视同 CC0），无署名义务。逐曲证据（来源 URL、许可 URL、取得日期、取证命令）见 `scripts/source-license-ledger.csv`。

## 5. 交付位置与验证

- 成品母版：`bgm/shared/`（WAV 44100 Hz / 2ch / 16bit PCM，高质量母版）。播放端采样率/声道/编码**等确认后**再转码，没有套用任何 Opus/24k 假设。
- 规格与逐条指标：`scripts/bgm-final-spec.json`（渲染规格）与 `scripts/bgm-final-manifest.json`（实测 LUFS / 真峰值 / 时长 / 接缝 / 增益 / SHA256）。
- 动作映射：`actions-audio-map.csv` / `.json`（27 行 = 14 个已注册动作 + 1 个舞蹈预留 + 12 条系统提示；语音引用 122 条）。
- 语音成品：`voice/zh/` 与 `voice/en/` 各 61 条（共 122 条，48kHz / mono / 24bit PCM 母版）。参数：中文 `zh-CN-YunxiaNeural` +6%/+0Hz；English `en-US-AnaNeural` +8%/-20Hz（-20Hz 沿用 R1 候选的引擎 prosody，**不是本轮新加的机械处理**）。逐条指标见 `scripts/voice-manifest.json`，台词与触发点见 `voice/index.csv` 与 `voice/README.md`。
- 语音电平：响度 **-18.79 ~ -17.97 LUFS（极差 0.82 dB）**、真峰值最大 **-1.50 dBTP**、削顶 0；其中 13 条做了线性收尾增益、12 条经前视峰值限制器削峰（最大削峰 3.41 dB），`forward_start`（中文）仍为 -18.79 LUFS，未强行压缩。
- 可听验证：双击 `audition-full.html`（全套语音 122 + BGM 成品 17，本机绝对路径，按动作对照中英）；选型历史见 `audition-round2.html`（童声 20 + BGM 17）。
- 自检：`python scripts\verify_deliverables.py --final` → 失败 0 项；BGM 成品 17/17 条真峰值 -12.01 ~ -1.50 dBTP、削波 0；全套语音 122/122、中英成对 61 行、SHA256 与 manifest 一致。

## 6. 约束遵守声明

- 未修改 ToyDogUnified 的任何运动 / 调度 / 安全停止代码，未烧录、未占用 COM10、未连接板子、未运行机器狗。
- 未购买、未充值、未使用按量计费接口；未注册新账号、未索取玩偶云密钥；未消耗主线 Jamendo 诊断预算。
- 未连接真实播放硬件 → **不声称真机通过**；播放载体缺失的事实见 `README.md` 第 1 节。

## 7. 语音侧（已定稿并完成）

旧音色（A1/A2/B1/B2/C1/C2/X1/X2）用户已确认**全部淘汰**，没有沿用任何一套。第二轮童声候选 20 条（`voice-audition-round2/`）用户选定 **R1-boy-spark 原音**，据此生成全套中英短语音 122 条：**61 条台词 × 中英两版**，覆盖 14 个已注册动作（开始 / 过程 / 结束）与 12 条系统提示（停止 / 取消 / 故障 / 完成 / 刹车 / 释放 / OTA / 调速四档 / 开机 / 待机）。

- 中文 61 条：`voice/zh/`；English 61 条：`voice/en/`
- 索引：`voice/index.csv`（61 行，中英对照 + 触发点 + 时长 / 响度 / 真峰值 / F0 / SHA256）
- **未生成过程语音的动作**：`turnLeft` / `turnRight` —— 源码 `phase()` 只有 `GAIT`、没有细分过程事件，不为凑数增加播报
- **完成 / 取消 / 故障语义分开**：完成只挂动作完成事件（`isFinished() -> phase()=DONE`），**不按时长猜成功**；故障音不使用成功语气
- 语音与 BGM **不永久混音**：分开交付，播放端各自控音量、各自可打断

### 7.1 播放策略变更（用户 2026-10-14 补充，同日细化）

- **动作执行期间只播 BGM**；**开始与过程不口播**（映射表 action 行 `voice_start_enabled=false`、`voice_mid_enabled=false`）。
- **动作正常完成后播一句**该动作的 R1 结束语音（`voice_end_enabled=true`，复用已生成的 `*_end_zh` / `*_end_en`；语言跟当前选择一致）。完成语音**非阻塞**：新动作到达时立即中止未播完的句子，不拖控制、不混进新 BGM。
- **取消 / 故障 / 急停不播成功台词**：`sys_stop` / `sys_cancel` / `sys_fault` 各自独立口播 + `bgm_cancel` / `bgm_cancel` / `bgm_fault` 提示音。
- **提示音 F1/F2/F3 保留**；`sys_complete` 行**不自己口播**（完成口播由动作结束句承担），完成提示音与完成语音**不机械叠加**，编排后续集成确定。
- 开始句与过程句降级为**备用素材**（不删除、不重合成），预留给 AI 对话与后续确有需要的系统提示。
- 完整口径（含 5 条实现要求与边界）见 `README.md` 第 4.2 节与 `../ToyDogUnified/docs/product-integration-plan.md` 第 11 节；映射表新增列：`voice_start_enabled` / `voice_mid_enabled` / `voice_end_enabled` / `bgm_start_event` / `bgm_stop_event` / `bgm_sync_policy`。
