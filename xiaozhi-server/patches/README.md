# xiaozhi-server 本地补丁目录（AITOY 玩偶线）

这个目录里的文件**只在本机生效**：它们通过 `docker-compose.yml` / `docker-compose.full.yml`
的挂载覆盖容器里的官方文件，容器重启即生效，不用改镜像、不用重建。

**活动 compose 是 `docker-compose.full.yml`**（项目 `xiaozhi-server`）。任何 up/recreate 都必须写：

```powershell
cd C:\AITOY\xiaozhi-server
docker compose -f docker-compose.full.yml up -d xiaozhi-esp32-server   # 只重建语音服务，db/redis 不动
```

> 绝不执行 `docker compose down -v`：`-v` 会删掉数据卷（MySQL 里的角色/智能体/音色配置就没了）。

## 一、B3（2026-10-07）新增的四个补丁

对应需求："叫一声名字云端要立马识别到是在叫他"、"只有摇晃时才播唤醒词"、
"云端回复要短（省 token、回得快）"。设备侧的改动在固件
（`esp-spot\example\xiaozhi_wakeword_up\main\application.cc`、`main\audio\audio_service.cc`），
服务端就是下面这四份：

| 文件 | 覆盖容器里的 | 上游 md5（改前） | 本补丁 md5 | 改了什么 |
| --- | --- | --- | --- | --- |
| `listenMessageHandler.py` | `core/handle/textHandler/listenMessageHandler.py` | `edb8ba4a908711007b6f77a58f2eca35` | `5fd34b55c6d1d2e9586919993cc2430f` | 认得出 150 个玩偶的**展示名**（64 个归一化键）：命中就把设备当成"被叫了名字"，并用**该玩偶的名字**当开场问候（原文只有智控台那 11 个通用助手名，且固定回"嘿，你好呀"） |
| `aitoy_wake_words.json` | `/opt/xiaozhi-esp32-server/patches/aitoy_wake_words.json` | —（新文件） | `3ee62223eae1187477cefa870dd20735` | 上面那张表：`归一化展示名 -> {zh/en/es: 展示名}`，由 `tools\gen-aitoy-wake-words.py` 从 `doll-voice\voices.json` 生成，**不要手改** |
| `agent-base-prompt.txt` | `agent-base-prompt.txt`（项目根） | `4cfbf03a588b1547de0cb867160f902a` | `2a792cd3fa5dd1547c60bf364e8c21fd` | 在 `</core_rules>` 之后插入 `<brevity_directive>`：常规回答 ≤2 句 20 词、被叫名字 ≤12 词一句、长内容只给第一小段、**单次回复硬上限 500 字**（2026-10-07 用户改的口径，与 `sys_params 105` 双保险）。全局模板，150 套人设一起生效 |
| `receiveAudioHandle.py` | `core/handle/receiveAudioHandle.py` | `c62370dd39ce3d0e6480c953e56896dd` | `414e5a65e9dbd24a2f8b8bc60c7f4882` | 唤醒后 `resume_vad_detection()` 的 `sleep(2)` → `sleep(0.3)`：原来那 2 秒会把孩子叫完名字后的第一句吞掉，表现成"要叫两次才灵" |

### 改完必须做的三件事

1. **改 `doll-voice\voices.json` 的唤醒词后**，重新生成表并校验：

   ```powershell
   python C:\AITOY\tools\gen-aitoy-wake-words.py --check   # 看是否与 voices.json 同步
   python C:\AITOY\tools\gen-aitoy-wake-words.py           # 不同步就重新生成
   python C:\AITOY\tools\check-wake-words.py               # 三处一致 + 包内唤醒阈值卡尺
   ```

2. **清缓存 + 重建容器**（prompt 模板和配置都缓存在 Redis，不清就还是老行为）：

   ```powershell
   docker exec xiaozhi-esp32-server-redis redis-cli -a xiaozhi_redis_pw del server:config sys:params
   docker exec xiaozhi-esp32-server-redis redis-cli -a xiaozhi_redis_pw --scan --pattern 'model:data*'
   # 上一步列出的键逐个 del；然后：
   cd C:\AITOY\xiaozhi-server; docker compose -f docker-compose.full.yml up -d xiaozhi-esp32-server
   ```

3. **确认容器里跑的就是这几个文件**（md5 与上表一致才叫生效）：

   ```powershell
   docker exec xiaozhi-esp32-server sh -c "md5sum /opt/xiaozhi-esp32-server/core/handle/textHandler/listenMessageHandler.py /opt/xiaozhi-esp32-server/agent-base-prompt.txt /opt/xiaozhi-esp32-server/patches/aitoy_wake_words.json /opt/xiaozhi-esp32-server/core/handle/receiveAudioHandle.py"
   ```

## 二、B3 同时改的数据库参数（不在本目录，但要一起记住）

脚本：`C:\AITOY\xiaozhi-server\b3-apply-server-params.py`（默认 dry-run，加 `--apply` 才写）。
改前真值与回滚 SQL 都在 `C:\AITOY\xiaozhi-server\b3-db-before.json`
（`--apply` 不会覆盖已存在的备份，第二次会写带时间戳的兄弟文件——改动前的真值必须留着）。
提示词补丁的生成/校验：`C:\AITOY\xiaozhi-server\b3-make-prompt-patch.py`（`--check` 只校验），
它拿的上游原文是 `patches\upstream\agent-base-prompt.txt`（本目录的 `upstream\` **不挂进容器**，
只作 diff 与重新生成的基准；同目录还有 `listenMessageHandler.py`、`helloHandle.py` 两份上游副本）。

| 位置 | 改前 | 改后 | 为什么 |
| --- | --- | --- | --- |
| `sys_params 302 close_connection_no_voice_time` | 120 | 20 | 说完话 20 秒就收工，省 token 也省电（唤醒一次开一次会话） |
| `sys_params 105 device_max_output_size` | 0（不限）→ 12000（B3） | **500**（2026-10-07 用户定：单次回复上限 500 字） | 云端回复长度硬上限，配合 `brevity_directive` 双保险；改前真值见 `b3-db-before-20261007-160518.json` |
| `sys_params 311 enable_websocket_ping` | false | true | 让服务端主动探活，减少"启动了但连不上" |
| `ai_model_config id='VAD_SileroVAD'` 的 `config_json` | threshold 0.5 / min_silence 700 | 0.4 / 400 | 云端对话的触发灵敏度调高一点（用户第 3 条：云端这一路偏钝） |

## 三、B3 之前的既有补丁（同一个目录，同一个挂载机制）

`aitoy_tts_fx.py`、`voice_fx.json`（TTS 音效注入与配置）、`doubao_stream_apikey.py`、
`huoshan_double_stream_apikey.py`（火山/豆包流式 ASR、TTS 的密钥与参数接线）、
`edge_tts_postprocess.py`（Edge TTS 后处理）。这些是更早的批次做的，改前请先看
`docs\计划_2026-10-07_玩偶线改造方案.md` 或找上一版提交记录，不要凭文件名猜。

## 四、回滚

- 补丁文件：`git checkout -- xiaozhi-server/patches/<文件>` 后用上游 md5 对应的原版覆盖（容器里那份就是原版，可 `docker cp` 出来），或者直接删掉 compose 里对应的挂载行再 recreate。
- 数据库：执行 `_tmp\b3\db-before.json` 里的 `rollback_sql` 四条。
- 缓存：每回滚一次都要按上面第 2 步清 `server:config` / `sys:params` / `model:data*`，否则回滚不生效。
