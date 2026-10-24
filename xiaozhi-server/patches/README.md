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
| `listenMessageHandler.py` | `core/handle/textHandler/listenMessageHandler.py` | `edb8ba4a908711007b6f77a58f2eca35` | `5fd34b55c6d1d2e9586919993cc2430f` | 认得出玩偶的**展示名**（现 91 个归一化键，59 角色×3 语；见文末 2026-10-13 节）：命中就把设备当成"被叫了名字"，并用**该玩偶的名字**当开场问候（原文只有智控台那 11 个通用助手名，且固定回"嘿，你好呀"） |
| `aitoy_wake_words.json` | `/opt/xiaozhi-esp32-server/patches/aitoy_wake_words.json` | —（新文件） | `0721cc9ae7f9bee26cb8d088e200bdc3`（wake-177；原 64 键旧版 `3ee62223…` 已被 2026-10-13 批次替换） | 上面那张表：`归一化展示名 -> {zh/en/es: 展示名}`，由 `tools\gen-aitoy-wake-words.py` 从 `doll-voice\voices.json` 生成，**不要手改** |
| `agent-base-prompt.txt` | `agent-base-prompt.txt`（项目根） | `4cfbf03a588b1547de0cb867160f902a` | `2a792cd3fa5dd1547c60bf364e8c21fd` | 在 `</core_rules>` 之后插入 `<brevity_directive>`：常规回答 ≤2 句 20 词、被叫名字 ≤12 词一句、长内容只给第一小段、**单次回复硬上限 500 字**（由 `connection.py` + `aitoy_reply_limit.py` 实施；`sys_params 105` 是每日累计额度，已禁用）。全局模板，150 套人设一起生效 |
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
   docker exec xiaozhi-esp32-server-redis redis-cli -a REDACTED del server:config sys:params
   docker exec xiaozhi-esp32-server-redis redis-cli -a REDACTED --scan --pattern 'model:data*'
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
| `sys_params 105 device_max_output_size` | 500（被误当单次上限） | **0**（禁用每日累计额度） | 该字段按设备、按日累计，设500会误播“明天再聊”；单次500由独立回复限流器实施 |
| `sys_params 311 enable_websocket_ping` | false | true | 让服务端主动探活，减少"启动了但连不上" |
| `ai_model_config id='VAD_SileroVAD'` 的 `config_json` | threshold 0.5 / min_silence 700 | 0.4 / 400 | 云端对话的触发灵敏度调高一点（用户第 3 条：云端这一路偏钝） |

## 三、B3 之前的既有补丁（同一个目录，同一个挂载机制）

`aitoy_tts_fx.py`、`voice_fx.json`（TTS 音效注入与配置）、`REDACTED.py`、
`REDACTED.py`（火山/豆包流式 ASR、TTS 的密钥与参数接线）、
`edge_tts_postprocess.py`（Edge TTS 后处理）。这些是更早的批次做的，改前请先看
`docs\计划_2026-10-07_玩偶线改造方案.md` 或找上一版提交记录，不要凭文件名猜。

## 四、回滚

- 补丁文件：`git checkout -- xiaozhi-server/patches/<文件>` 后用上游 md5 对应的原版覆盖（容器里那份就是原版，可 `docker cp` 出来），或者直接删掉 compose 里对应的挂载行再 recreate。
- 数据库：执行 `_tmp\b3\db-before.json` 里的 `rollback_sql` 四条。
- 缓存：每回滚一次都要按上面第 2 步清 `server:config` / `sys:params` / `model:data*`，否则回滚不生效。

## 2026-10-08：单次回复500字，后续轮次可继续

`connection.py` 覆盖 `core/connection.py`，`aitoy_reply_limit.py` 挂到容器 `patches/`。
每次顶层回答新建500字符预算，流式文本、direct_answer与工具递归共用该轮预算；下一轮重置。
FIRST/LAST与非文本音频消息保留，达到上限只停止当前文本输出，不关闭设备会话。
MySQL每日额度设0后须清 `sys:params` / `server:config` 缓存，并重连设备或重启语音服务，避免旧连接仍拿500。
本次数据库和设备配置API均已回读0，容器实际单次限制为500。

## 2026-10-10：明确云端灯圈口令

`aitoy_lighting.py` 挂到容器 `patches/`，由 `receiveAudioHandle.startToChat` 在普通聊天前按完整句匹配灯光口令，直接调用设备 MCP，兼容当前 `nointent` 角色。否定、引述和普通聊天不做关键词控制；无对应灯圈能力的设备保持旧流程。后台异步调用释放 WebSocket 接收循环，工具 ID 避开 1/2、按新句子丢弃迟到回执、保留单次500字预算。

`python -m unittest discover -s xiaozhi-server/tests -v` 运行离线检查。部署只更新语音服务容器；不需要清角色/提示词缓存、不写数据库、不烧录板子。口令、部署证据和回滚见 `docs/云端灯圈口令_20261010.md`。

## 2026-10-13：C1 判据修复 + 唤醒词表 wake-177 + sitecustomize v10 收编

- **`build-test-profile.bat` 自检 6/6 判据修复**（仓库根目录）：原用 `findstr /x` 整行精确匹配
  `sdkconfig.console-test-v1b`（LF-only 行尾文件）恒不命中 ⇒ "编译完成却记 exit 2" 假失败
  （单档 en-bear_teddy 复现 + 无编译隔离验证）。改为 `findstr /r /c:"^…"` 锚定匹配（LF/CRLF 通吃）。
  修复后 24 档全量重编 24/24 全绿（`--jobs 2` 降并行），门禁三连全过。
- **唤醒词表再生成（wake-177）**：59 角色 × 3 语 = 177 条 / 91 个归一化键，
  由 `tools\gen-aitoy-wake-words.py` 从 voices.json 生成，md5 `0721cc9ae7f9bee26cb8d088e200bdc3`。
  云端现役表与本地同源（云 raw=CRLF 变体，LF 规范化后与本文件逐字节相同，sha256 `b78224c5…c150`）。
- **`sitecustomize.py` 收编（v10，md5 `ef3008ff2206d1a9899d293c5e3b3d67`）**：**云端专用补丁**
  （挂到容器 site-packages，不在本地 compose 挂载之列；本目录仅留版本化原件）。
  v10 = v9 末尾追加 get_weather 凭据注入（读 `/opt/xiaozhi/data/aitoy_weather.json`，
  开关 `AITOY_WEATHER_CONFIG=0`，删 json 即回滚）。部署与三语抽查证据见云端交接文档 / 台账。
- **本批新入库文件**：`aitoy_cost_guard.py`（成本护栏 v2）、`aitoy_lighting.py`、`aitoy_reply_limit.py`、
  `connection.py`、`upstream/connection-before-reply-limit.py`。

## 2026-10-16：B9 核心两件（LAST 等待可中断 + 在途批次作废）

**云端专用补丁**（挂到容器 `core/`，不在本地 compose 挂载之列；本目录仅留版本化原件）——
这是本目录第一次覆盖官方**核心**文件（此前只覆盖 `receiveAudioHandle.py`、`connection.py`、`dog_r1_edge731.py`、`listenMessageHandler.py` 等 handle/provider 级文件，不涉及 `core/handle/sendAudioHandle.py` 与 `core/utils/` 下的件）。

- `sendAudioHandle.py`（覆盖 `core/handle/sendAudioHandle.py`）：上游 sha256 `9b9dba36…` ⇒ 本补丁 `5bb3f075…`（+33 −1）。
  `_wait_for_audio_completion` 的无界等待改成 50 ms 有界轮询 + 「本轮已被取代」短路，并调用限速器的新方法作废在途批次。
- `audioRateController.py`（覆盖 `core/utils/audioRateController.py`）：上游 sha256 `f0869f1f…` ⇒ 本补丁 `338cca5f…`（+21 −0）。
  新增 `cancel_pending(reason)`（= 上游 `reset()` + 一条 INFO 日志 + 返回丢弃包数）。
- 修的是什么：换曲口令后被取代的 LAST 会占住唯一播放线程约 9 s，新回合引导语 PUT→GET 9.095 s 超出 8 s 引导窗口 ⇒ 音乐 withheld、
  旧代还在出厂 149 帧。gate9 实测：加本件后 S5 三条断言转绿（58/58），旧代 282 包被作废（`reason=superseded dropped=282`），旧曲尾巴 150 帧 → 0；
  11 行回归 + cross 行全 `rc=0`，无影子对照仍 `rc=4`（三条 S5）。
- 部署与回滚、证据清单、复算命令：`_tmp\takeover-20261013\music-batch\CHANGES-B9.md`
  （compose 两条 `:ro` 行 + `docker compose -f docker-compose.cloud.yml up -d xiaozhi-esp32-server`；回滚=删两行重建）。
- 状态：**已于 2026-10-16 00:34:28 CST 部署到生产**（范围＝只上核心两件；音乐路由未动，仍是 R12-FINAL `96ddf454…`）。
  部署后容器 `Up (healthy)` / `RestartCount=0`，容器与宿主 `/opt/xiaozhi/patches/` 同 sha（`5bb3f075…` / `338cca5f…`），容器内 import 检查打印
  `SUPERSEDE_POLL_INTERVAL 0.05` 与 `cancel_pending_callable True`；compose 两条 `:ro` mount 行落 107/108 行，头部变更注记 `# [16]`（37–43 行）。取证：
  `_tmp\takeover-20261013\music-batch\evidence\b9-deploy\deploy-evidence.txt`。
- 回滚（约 30 s）：`sudo -n cp -a /opt/xiaozhi/docker-compose.cloud.yml.bak.20261016-003422 /opt/xiaozhi/docker-compose.cloud.yml && cd /opt/xiaozhi && sudo -n docker compose -f docker-compose.cloud.yml up -d xiaozhi-esp32-server`，
  再核容器 sha 回到 `9b9dba36…` / `f0869f1f…`；或 `sudo -n bash /tmp/b9-deploy/_host_b9_deploy.sh rollback`。宿主两件留着不影响（不挂载即不生效）。
