# 压测与模拟设备工具（tools/loadtest）

> 用途：①**云侧语言通道预检**（不需要板子）②**单机容量曲线**（选出 `C_host`：一个实例能稳定带多少路说话）
> 依赖：Python 3.7+ 与 `websockets`（`pip install websockets`）——已在本机装好

---

## 1. 它是什么

一个**协议正确的模拟玩偶**：握手 → 说话（直接回放 `doll-voice` 里现成的 Opus 语音包）→ 收 TTS 音频 → 记录延迟。
所以它既能在**没有硬件**的情况下验证"服务器 + 云端 ASR/TTS + 人设"整条链路，也能横向复制成 N 个来做压测。

协议要点（读自服务端代码 `core/connection.py`、`core/handle/textHandler/*`）：
- `/xiaozhi/v1/`，头里带 `device-id` + `client-id`
- 文本帧：`{"type":"hello",...}`、`{"type":"listen","state":"start"/"stop","mode":"auto"}`
- 二进制帧：**裸 Opus 包**（60ms/包，16 kHz）——正好等于我们语音包的格式

## 2. 文件

| 文件 | 作用 |
|---|---|
| `ogg_opus.py` | 从 `doll-voice\<角色>\<语言>\ogg\*.ogg` 里读出 Opus 包（纯标准库） |
| `device_sim.py` | 单个模拟设备；`__main__` 直接跑一台，用来做语言预检 |
| `run_load.py` | N 台并发，阶梯加压，统计延迟/错误并存 CSV |
| `prep-group.ps1` | **一键准备一组**：刷对固件 + 资源包 + 云端绑定，并打印验收卡（`-Role santa -Lang en -Line console`） |
| `sweep_variants.ps1` | **逐套验证"本地声音 == 对话声音"**：改绑定 → 用该套语音包说话 → 断言云端音色等于 `voices.json`、回复语言正确 → 写 `christmas-assets\cloud-sweep-<日期>.csv`（`-Variants en,es,zh`） |
| `apply-voice-matrix.ps1` | **改完音色一键同步云端**：从 `doll-voice\voices.json` 写 ai_tts_voice / tts_rate / agent_name / 人设，清缓存、重启、自检（`-WhatIf` 先看差异） |
| `set-es-asr.ps1` | 西语 ASR 一行切换 provider（`-Provider qwen\|vosk\|groq\|doubao`） |
| `setup-vosk-es.ps1` | 装离线西语 Vosk 模型并配到 7 个 `*_es` 智能体（备选路线） |
| `enable-groq-asr.ps1` | 切 Groq Whisper 做西语 ASR（需 Google 登录，留作备用） |

## 3. 常用命令

```powershell
cd C:\AITOY\tools\loadtest

# 单台：验证"服务器听得懂吗/答得对吗"（音频用该语言的语音包片段）
python device_sim.py --role santa --lang zh                 # 中文
python device_sim.py --role santa --lang en --clip wake.ogg # 英文
python device_sim.py --role santa --lang es --clip wake.ogg # 西语

# 压测：8 台设备、每台 2 轮
python run_load.py --devices 8 --turns 2 --ramp 8 --out load-8.csv

# 边压测边看服务器资源（另开一个窗口）
docker stats xiaozhi-esp32-server
```

## 4. 怎么看结果

- **`first TTS` P50/P95**：从"说完话"到"听到第一个音"——用户感知的响应速度，压测中它先变差再失败；
- **`successful devs` / `errors`**：错误类型会告诉你是**配额**还是**本机**问题；
- **撞墙顺序**（实测经验）：**火山并发配额 → 带宽 → 单机 CPU/线程**。

**已实测的两个结论（2026-09-22；2026-09-28 更新）**
1. `--devices 4` 时 **2/4 成功**：2 路 TTS 正常、另 2 路被服务端关闭（免费档 2 并发）→ 印证"配额是第一个墙"。
2. 语言能力（**2026-09-28 现状**）：三语全通 —— 自建线 **135 个智能体**（45 角色 × 3 语）统一用 **火山（豆包）2.0**
   （与本地语音包同一把嗓子；变调/回声由 `xiaozhi-server\patches\voice_fx.json`——106 条配方——在云端跑同一条 ffmpeg 链），
   西语 45 个 `*_es` 的 ASR 用**阿里云百炼 Qwen3-ASR**。
   验收证据：`christmas-assets\cloud-sweep-45-final-20260928.csv`（45 套收口）+ `cloud-sweep-sku90-{zh,en,es}.csv`（本轮新 90 槽 = 30+30+30 PASS）。
   历史结论（火山音色未授权等）见 `_archive\老文档\ESP-Spot玩偶_十万台架构设计.md` §9。

## 5. 做容量曲线的步骤（推荐）

1. 先在火山控制台把 TTS/ASR 并发买到 **100**（¥30 档），否则曲线在 2 就断了；
2. `--devices 10/25/50/100/200` 逐档跑，每档 2~3 轮/设备；
3. 同档记录 `docker stats` 的 CPU%（目标 60~70% 为红线）与内存；
4. **CPU 到红线时的并发数 = `C_host`**，代入架构文档 §5 的公式算总台数；
5. 把 CSV 与 `docker stats` 输出留档——这是向火山谈企业配额的材料。

> 提醒：压测走真实云端 API，会产生少量费用（每轮 1 次 ASR + 1 次 LLM + 1 次 TTS），按需控制轮次。
