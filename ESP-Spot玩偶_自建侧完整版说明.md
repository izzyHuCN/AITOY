# 自建侧 · 完整版（智控台）部署与一玩偶一人设

> **现役口径（2026-09-28）**：云端 **135 个智能体**（`ag_<角色>_<语言>`，45 角色 × 中/英/西）；
> 音色现役 = **火山（豆包）2.0**（`TTS_HuoshanApiKey`，与设备本地语音包**同源**；edge 只作回滚腿）；
> 中/英 90 个智能体走火山豆包 ASR，西语 45 个 `*_es` 走**阿里云百炼 Qwen3-ASR**。
> **§1/§2/§5/§6/§7 里写着"21""7 套""14 套"的地方都是 2026-09-22 的当时状态，数字一律以本条为准**（§6 的火山故障已解决，只作历史排查记录）。
>
> 历史状态（2026-09-22 晚）：**已切换完成并验证通过**——21 套人设灌入智控台，设备按 MAC 自动拿到自己的人设、音色、模型。

---

## 1. 现在是什么形态

| 组件 | 状态 |
|---|---|
| 4 个容器 | ✅ 全跑着：`xiaozhi-esp32-server`（语音）+ `-web`（智控台）+ `-db`（MySQL）+ `-redis` |
| 语音服务模式 | ✅ **API 模式**（`data/.config.yaml` = 最小配置 + `manager-api`，`.config.yaml.local-mode` 是切换前的备份） |
| **135 个智能体** | ✅ 已灌入（`ai_agent`，45 角色 × 3 语），每套人设 = `doll-voice\<角色>\<语言>\persona.txt`，音色 = 与触摸语音包**同一位火山音色**（`voices.json` 的 `volc_voice`） |
| 测试设备 | ✅ 本板 MAC `d0:cf:13:31:64:4c`（2026-09-22 时绑定 **圣诞小熊·中文** `ag_bear_zh`；**现役绑定以 `ai_device` 表为准**） |
| 设备鉴权 | ⚠️ 已关闭（`server.auth.enabled=false`，本地测试用；公网部署要开回来） |
| 智控台端口 | 8002 **绑到所有网卡**（完整版模式下设备的签到/取地址由智控台负责，所以娃娃必须能访问它） |
| 设备地址 | 控制台参数 `server.websocket = ws://192.168.0.104:8000/xiaozhi/v1/`、`server.ota = http://192.168.0.104:8002/xiaozhi/ota/`（**这两个必须在智控台里配**，否则 OTA 会回 "缺少 ota 地址"） |

**已验证的证据**（服务端日志，2026-09-22 22:42；音色值已在 2026-09-26 全量重选后更新）：
```
异步获取差异化配置成功: {"ASR": {"ASR_DoubaoStreamASRApiKey": {...}},
 "TTS": {"TTS_EdgeTTS": {"type": "edge", "private_voice": "zh-CN-YunxiNeural", ...}},
 "selected_module": {... "Intent": "Intent_nointent" ...},
 "prompt": "你是住在这个毛绒玩偶里的\"圣诞小熊\"..."}
使用快速提示词: 你是住在这个毛绒玩偶里的"圣诞小熊"...
```
换成 `ag_santa_es` 后日志立刻变成 `private_voice: es-ES-AlvaroNeural` + `Papá Noel` 人设 → **换绑定 = 换人设**，成立。
（现役 **135 个**智能体的音色/语速由 `tools\loadtest\apply-voice-matrix.ps1` 从 `doll-voice\voices.json` 同步；
变调/回声槽位另有 `patches\voice_fx.json` 配方（**106 条**，由 `doll-voice\make-voice-fx.py` 自动派生），云端会打 `[aitoy] 后期处理已应用 ...` 日志。
上面那段 `private_voice: zh-CN-YunxiNeural` 是 2026-09-22 的 edge 记录；**现役火山腿**的日志形态与首字延迟见交接 v3 §3.3。）

---

## 2. 怎么用（你自己动手的部分）

**看结果**：浏览器 `http://127.0.0.1:8002`（或局域网 `http://192.168.0.103:8002`）
→ **智能体管理** 能看到 **135 个**（命名 `ag_<角色>_<语言>`，如 `ag_santa_zh`）；**设备管理** 能看到测试板那一条。

**换某个设备的角色**（两种方式，二选一）：
1. 智控台界面：设备管理 → 编辑 → 选智能体 → 保存；
2. 命令行（我常用，秒级）：
```powershell
docker exec xiaozhi-esp32-server-db mysql -uroot -pxiaozhi_db_pw -e "use xiaozhi_esp32_server; UPDATE ai_device SET agent_id='ag_santa_zh' WHERE mac_address='d0:cf:13:31:64:4c';"
```
`agent_id` 命名规则：`ag_<角色>_<语言>`，例如 `ag_santa_zh`、`ag_bear_en`、`ag_pumpkin_monster_es`。

**改某套人设**：改 `doll-voice\<角色>\<语言>\persona.txt` 后重新灌一次
（或直接在智控台界面里编辑该智能体的「角色介绍」）。

**没绑定的设备会怎样**：被要求绑定（设备会念 6 位验证码），在智控台设备管理里填码即可。

**回退到"全局单一人设"**（1 分钟）：
```powershell
cd C:\AITOY\xiaozhi-server
copy data\.config.yaml.local-mode data\.config.yaml
docker compose -f docker-compose.full.yml restart xiaozhi-esp32-server
```

---

## 3. 关键机制（为什么这么配）

- 上游要求：走智控台时 `.config.yaml` **必须是最小配置**（只留 `server` + `manager-api`），
  否则 Python 侧直接 `ValueError` 退出。模型、密钥、音色、人设**全部在智控台**（MySQL）里。
- 每台设备连接时：Python 侧 `POST /config/agent-models`（带 `device-id`）→ 智控台按设备绑定的智能体返回
  **人设 prompt + 每设备的模型/音色**（`private_voice`）→ 这台娃娃就用自己那套。
- 因此**量产形态 = 一份 app + 一份语音服务 + 一台智控台**，角色差异全在数据库里。

---

## 4. 本次踩到并解决/记录的坑

| 坑 | 现象 | 处理 |
|---|---|---|
| 智控台配置缓存 | 直接改 MySQL 后接口仍返回旧值（比如 ASR 默认还是 FunASR） | 清 Redis 缓存键：`server:config`、`sys:params`、`model:data:*`，再重启 `-web` |
| **`server.ota` / `server.websocket` 在智控台里配** | 只配 `.config.yaml` 不够：完整版模式下 OTA 接口由智控台提供，会回 "缺少 ota 地址" | 在 `sys_params` 里设这两项（见 §1 表） |
| 完整版模式下 Python 侧**没有 OTA 路由** | `curl :8003/xiaozhi/ota/` 404 | 这是上游客意设计（`http_server.py`：`if not read_config_from_api:` 才注册 OTA）→ 设备的签到地址要指向智控台 |
| 设备鉴权 | 智控台默认 `auth.enabled=true`，设备不带 token 会被拒（客户端只看到 1000 关闭） | 本地测试关掉；公网部署用白名单 `allowed_devices` 或发 token |
| 服务器级 ASR 仍是 FunASR | 启动日志 `初始化组件: asr成功 ASR_FunASR` | 只影响**未绑定设备**（绑定设备走各自的模型）；想彻底改好看，在智控台"语音管理"里选默认 ASR（此项不阻塞） |
| 音色来源 | 智控台目录里有 ≠ 能出声 | **现役 = 火山（豆包）2.0**（已授权池：中 39 / 英 27 / 西 11，逐槽见 `voices.json`）；EdgeTTS 只作回滚腿 |

---

## 5. 桌面上的文件

| 文件 | 作用 |
|---|---|
| `docker-compose.full.yml` | 完整版编排（4 服务）；`docker-compose.yml` 仍是单服务版，可随时切回 |
| `seed_agents.sql` | **135 套**智能体 + 模型 + 音色 + 测试设备的**种子数据**（⚠️ 含火山单 Key 与 DeepSeek Key，勿外发、勿入库） |
| `data/.config.yaml` | 当前（API 模式最小配置）；`data/.config.yaml.api-mode` 同内容模板；`data/.config.yaml.local-mode` = 切换前的本地模式备份 |
| `data/.config.yaml.bak-before-multilingual` | 更早的备份 |

---

## 6. ~~当前唯一阻塞~~ 已解决：火山资源曾被拒（2026-09-22 历史记录）

> ✅ **已解决（2026-09-26）**：火山恢复授权，并且从那天起**火山（豆包）2.0 就是现役 TTS**（本地包与云端对话同源）。下面只作历史排查记录保留。

探针结果（2026-09-22 22:50，容器内直连火山）：

```
ASR duration    volc.seedasr.sauc.duration     DENIED  requested resource not granted
ASR concurrent  volc.seedasr.sauc.concurrent   DENIED  requested resource not granted
ASR bigasr v1   volc.bigasr.sauc.duration      DENIED  requested resource not granted
TTS 2.0         seed-tts-2.0                   DENIED  requested resource not granted
TTS 1.0         volc.service_type.10029        DENIED  requested resource not granted
```

**判断依据**：同一把 Key、同一套请求头在 22:42 还能正常识别+合成；错误是"资源未授权"而不是"Key 无效"；
连我从未用过的 TTS 1.0 资源也被拒 → **账号侧的授权/额度状态变了**（试用到期、欠费、或那把 Key 的"授权资源"被改动）。

**你要做的（5 分钟）**：
1. 火山控制台 → 语音技术 → **API Key 管理**：确认这把 Key 勾选授权了「流式语音识别 2.0」与「语音合成 2.0」；
2. 看**用量/欠费/试用到期**提示；必要时按量购买（TTS 100 并发档约 30 元起）；
3. 恢复后**不用改任何代码/配置**（Key 与 resource_id 都没动），娃娃和小智就能继续对话。

> 这条对**两条线路都有影响**：小智官方线路用的是平台自己的语音服务（不受影响）；
> 自建线路（线路 B）在火山恢复前，娃娃能连上、能拿到人设，但**听不见也说不出来**。
---

## 7. 西语的"听懂"：本地 Vosk（离线，不需要任何外网账号）

**背景**：火山流式 ASR 只支持中英文（实测多语种模式 + `language: es-es` 也不行）→ 西语娃娃"能说不能懂"。

**已落地的方案（离线）**：
- 镜像自带 `vosk`（0.3.45），控制台自带 `ASR_VoskASR` 行（`type: vosk`，`model_path` 为空）。
- 装一个小型西语模型 `vosk-model-small-es-0.42`（54MB）到 `C:\AITOY\xiaozhi-server\models\`，
  compose 里**只挂这个子目录**：`./models/vosk-model-small-es-0.42:/opt/xiaozhi-esp32-server/models/vosk-model-small-es-0.42`
- 把 `*_es` 智能体的 `asr_model_id` 指向 `ASR_VoskASR`（**按智能体切换**，中英文继续用豆包，互不影响）。当时是 7 个 `*_es` / 14 套中英，**现役 = 45 个 `*_es` / 90 个中英**。
- 一键复现/重装：`powershell -File C:\AITOY\tools\loadtest\setup-vosk-es.ps1`（走代理下载 → 解压 → 写控制台 → 清缓存 → 重建容器 → 自动验证一条西语会话）。

**⚠️ 两个必须记住的坑**：
1. **不要整目录挂载 `./models`**——那会盖掉镜像自带的 Silero VAD 模型（`models/snakers4_silero-vad/...`），
   容器会崩溃重启，日志报 `Load model ... silero_vad.onnx failed`。
2. 改完控制台模型行要**清 Redis 缓存**（`model:data:ASR_VoskASR`、`server:config`、`sys:params`）再重建容器。

**实测结果**：西语音频被正确识别成西语文本，娃娃用西语人设回答；**西语 7 套全部通过**（当时的 7 套；现役西语 **45 套**走百炼，明细见 `christmas-assets\cloud-sweep-sku90-es.csv` 与 `cloud-sweep-45-final-20260928.csv`）。
已知取舍：small 模型识别率一般（长句常只抓到前半句，于是娃娃会礼貌地说 "no te he entendido" ——这恰好是各人设里写好的"听不懂就请对方换说法"行为）。

**精度升级路径（可选）**：
- **阿里云百炼 Qwen3-ASR-Flash**（推荐，国内直连）：官方支持西班牙语等 11 语种、可自动判语种。
  控制台里已有 `ASR_Qwen3Flash` 行（`type: qwen3_asr_flash`、`base_url: https://dashscope.aliyuncs.com/compatible-mode/v1`、`model_name: qwen3-asr-flash`、`enable_lid: true`）。
  拿到 DashScope key 后：填 key → 把这 7 个 `*_es` 智能体的 `asr_model_id` 改成 `ASR_Qwen3Flash` → 清缓存重启。
- Groq Whisper（`ASR_GroqASR` + `tools\loadtest\enable-groq-asr.ps1`）——需要 Google 账号登录，当前用户登不进去，留作备用。
- 生产环境若西语出货量大，也可自建 Whisper（GPU）或直接用百炼的付费档。

### 7.1 已切到阿里云百炼 Qwen3-ASR-Flash（精度更好，2026-09-23）

- 控制台行：`ASR_Qwen3Flash`（`type: qwen3_asr_flash`、`base_url: https://dashscope.aliyuncs.com/compatible-mode/v1`、`model_name: qwen3-asr-flash`），
  45 个 `*_es` 智能体的 `asr_model_id` 指向它；中英文 90 个仍走豆包。（2026-09-23 切换时是 7/14，2026-09-28 扩产后为 45/90。）
- **必加一个字段**：`"language": "es"`。不加的话，短西语句子（如 "¡Jo jo jo!"）会被判成中文写成"嚯嚯嚯"（内容对、语种错）；
  加上之后整句识别准确：`neck_1.ogg` 被正确听成 "Aquí cuelga mi campanita"。
- 一键切换（四种 provider）：`powershell -File C:\AITOY\tools\loadtest\set-es-asr.ps1 -Provider qwen -ApiKey sk-xxx`
  （也可 `-Provider vosk` 用离线模型、`-Provider groq` 用 Whisper、`-Provider doubao` 回退；脚本会自动清缓存、重启、跑一条西语验证并把绑定恢复）。

**西语 ASR 三个选项的取舍**（都在 `set-es-asr.ps1` 里一行切换）：

| Provider | 账号/网络 | 精度 | 费用 | 适用 |
|---|---|---|---|---|
| **qwen（当前）** | 阿里云百炼 key，国内直连 | 好（整句准确） | 按量，极低 | 推荐：验收与量产首选 |
| vosk | 无（模型内置） | 一般（长句常只抓前半句） | 0 | 断网/离线演示、成本敏感期 |
| groq | 需 Google 登录（国内登不进） | 好 | 免费档 | 备用 |
