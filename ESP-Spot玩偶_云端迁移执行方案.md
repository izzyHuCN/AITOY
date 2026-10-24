# ESP-Spot 玩偶 · 云端迁移执行方案（2026-09-26 版，给下一个 AI 执行）

> **目标**：把本机 Docker 里的**自建栈（语音服务 + 智控台 + MySQL + Redis）**搬到一台云服务器，
> 让方案一（离线款，用云做 OTA/固件分发）与方案二（旗舰智能，用云做人设/对话）**共用同一台机器**。
> **规模**：测试阶段 **1 台就够**（本机实测 4 容器常驻 2~3 GB）；更大规模见 `ESP-Spot玩偶_服务器规模方案.md`。
> **前置阅读**：`ESP-Spot玩偶_交接文档_20260926.md`（§3 配置与密钥、§5 危险操作、§4 坑）。
> **配套资产**：`deploy\`（脚本 + 密钥 + 导出件）、`_archive\老文档\ESP-Spot玩偶_采购与上云步骤.md`（选型与价格参考）。

---

## 0. 给执行 AI 的原则

1. **一次只做一步**，每步告诉用户"点哪里/填什么"，并给出**验收命令**（能自己跑的自己跑）。
2. **密钥只在服务器与本机 DB**：不写仓库、不写固件、不发外部；服务器密码不要贴公共渠道。
3. **改配置前先备份**（`deploy\backup.sh`），**改镜像前后打快照**，**固件里只写域名**。
4. 需要用户做的（买服务器、控制台点选、域名实名）写成"请你做"清单，等回复再继续。
5. **每一步都要有可验证的证据**（curl 返回、SQL 行数、报表 CSV），不要"应该好了"。

---

## Phase 0 · 采购（用户操作，AI 给清单）

**只需要 1 台**（预估能带 100 台以内的设备同时说话；这是测试期配置）。

| 项 | 建议 | 说明 |
|---|---|---|
| 服务器 | **腾讯云轻量应用服务器 · 4核8G**（约 200~230 元/月，促销更低） | 2核4G（60~90 元/月）也能跑，压测余量小 |
| 镜像 | **Ubuntu 22.04/24.04 系统镜像** | ⚠️ 不要"应用镜像"（宝塔/WordPress 之类会抢端口） |
| 地域 | 上海/广州/北京 | 大陆延迟最低；香港免备案但绕路 |
| 时长 | 先买 1 个月 | 跑通再续长周期（折扣大） |
| 登录方式 | **密钥对**（用 `deploy\keys\aitoy_cloud.pub`，**RSA**，腾讯轻量只收 RSA） | 绑了密钥后密码登录会失效 |
| 安全组/防火墙 | 入站放 **22（限自己 IP）+ 8000 + 8002 + 8003**；**不放** 3306/6379 | 正式化后只开 443 |
| 域名 | **可选**：现在买可省事（固件只写域名，换机零重烧） | 大陆节点 + 域名需**备案**；备案期间先用 IP+端口 |

**买完请用户回话这 3 样**：公网 IP、登录用户名（Ubuntu 镜像一般是 `ubuntu`/`root`，不确定就写"不确定"）、是否已买域名。

**验收**：AI 能 SSH 上服务器执行 `uname -a`。

---

## Phase 1~2 · 一键部署（AI 执行）

### 2.0 本机准备（一次性，已完成但可复核）
```powershell
powershell -File C:\AITOY\deploy\export-local.ps1        # 导出件 → deploy\out\（含 db.sql / 编排 / 配置 / 补丁 / 离线模型）
bash C:\AITOY\deploy\verify-dump-import.sh               # 导库彩排：临时 MySQL 比对行数+MD5（2026-09-26 实测 5 张表全一致）
```

### 2.1 一条命令上传 + 起栈
```powershell
powershell -File C:\AITOY\deploy\first-deploy.ps1 -Server <公网IP>
#   自动：试登录用户(root/ubuntu/lighthouse…) → 上传 → 01-init-server.sh（docker/时区/ufw）
#        → 02-deploy-stack.sh（4 容器 + 导库 + 打印 ai_agent 行数，应为 135）
#   先只体检不上传：加 -OnlyCheck      不用 Vosk 离线模型：加 -SkipModels
```

**验收**：
```bash
docker compose -f /opt/xiaozhi/docker-compose.full.yml ps          # 4 个容器 Up
docker exec xiaozhi-esp32-server-db mysql -uroot -pREDACTED -N \
  -e "USE xiaozhi_esp32_server; SELECT COUNT(*) FROM ai_agent;"     # = 135
docker exec xiaozhi-esp32-server-db mysql -uroot -pREDACTED -N \
  -e "USE xiaozhi_esp32_server; SELECT mac_address, agent_id FROM ai_device;"   # 板子绑定仍在
```

---

## Phase 3 · 云端配置改为公网地址（AI 执行，最容易漏的两处）

1. **智控台【参数管理】**（不是 `.config.yaml`！）：
   ```
   server.websocket = ws://<公网IP或域名>:8000/xiaozhi/v1/
   server.ota       = http://<公网IP或域名>:8002/xiaozhi/ota/
   ```
   漏配 `server.ota` → 设备会收到"缺少 ota 地址"。
2. **清缓存 + 重启**：
   ```bash
   bash /opt/xiaozhi/deploy/update.sh cache && bash /opt/xiaozhi/deploy/update.sh all
   ```
3. 若继续用 Vosk：确认 compose 里**只挂子目录**（整目录挂 `./models` 会盖掉镜像里的 Silero VAD → 容器崩溃）。

**验收**：
```bash
curl -s http://<公网IP>:8002/xiaozhi/ota/ -H "device-id: d0:cf:13:31:64:4c" | head -c 400
#  返回里的 websocket.url 应为公网地址
```

### 3.5 ⚠️ 设备侧地址怎么切（关键）
设备**第一次连的是固件里烤的 OTA 地址**，所以云端迁走后固件必须指向新地址，二选一：

| 方案 | 做法 | 代价 |
|---|---|---|
| **A（推荐，长期）** | 把 `sdkconfig.console` / `sdkconfig.console-en` 的 `CONFIG_OTA_URL` 改成 **域名**（`https://<域名>/xiaozhi/ota/`），重编重烧 | 需要域名（大陆要备案）；之后换机只改 DNS，**已出货的娃娃零重烧** |
| B（临时验证） | 设备配网页 Advanced 里"自定义 OTA 地址"填新地址 | ⚠️ **会持久覆盖编译地址**（NVS），验证完必须回去清空；量产绝不能用 |

**烧固件会覆盖资源分区** → 烧完**必须再烧一次角色资源包**：
```powershell
C:\AITOY\build-console.bat cn flash                # 或 en（英/西包用）
C:\AITOY\flash-assets.bat pumpkin_pillow zh         # 恢复该角色的资源包
```

---

## Phase 4 · 云端验收（AI 执行 + 用户配合）

```powershell
# 135 套云端对话自动验证（把 host 换成公网 IP/域名）
cd C:\AITOY\tools\loadtest
powershell -File sweep_variants.ps1 -Variants en,es,zh -Clip boot.ogg     # 期望 135/135 PASS
```
- 报表：`christmas-assets\cloud-sweep-<日期>.csv`（含"云端音色 == 期望音色""语言判定"）
- **真机抽测（用户）**：唤醒 → 4 个触摸点 → 3 句对话（话术见 `135套验收清单.md`；原名 21套验收清单.md）
- **判据**：串口 `OTA server in use:` 指向新地址 + `voice pack: 16/16 clips present` + 唤醒有本地应答 + 对话音色与本地同一把嗓子（服务器日志有 `[aitoy] 后期处理已应用 ...`）

---

## Phase 5 · "以后改配置很方便"的机制（本项目已备好）

| 改什么 | 最快路径 | 注意 |
|---|---|---|
| 某角色的人设/音色/语言 | **智控台网页**（`http://<IP>:8002` → 智能体管理） | 改完接口仍返回旧值 → `update.sh cache` 再重启 `-web` |
| 批量（135 智能体重灌、换 ASR/TTS 供应商） | **本机改 → 一键推**：`tools\loadtest\apply-voice-matrix.ps1`（音色矩阵）/ `set-es-asr.ps1`（西语 ASR）/ `deploy\seed-agents.sql`（模板） | 改前 `deploy\backup.sh` |
| 配置文件 / 补丁 / 离线模型 | `powershell -File C:\AITOY\deploy\sync-to-cloud.ps1 -Server <IP> -What config\|patches\|models\|all` | 脚本会先让云端备份，再推送并重启相关容器 |
| 回滚 | `bash /opt/xiaozhi/deploy/restore.sh /opt/xiaozhi/backup/db-<时间戳>.sql.gz`；镜像升级前先快照 | `update.sh pull` 升级前**必须**备份+快照 |

**升级策略**：镜像 **tag 钉死**（`server_latest` → 具体 digest）；升级前 `backup.sh` + 云厂商快照；升级后跑一次 `sweep_variants.ps1`。

---

## Phase 6 · 正式化（可选，等有域名/客户时做）

1. 域名解析到服务器 → 智控台参数把 `ws://`/`http://` 换成 **`wss://`/`https://`域名**；
2. 前置 **nginx + TLS**（acme.sh DNS 验证，只开 443），`/xiaozhi/v1/` → 8000、`/xiaozhi/ota/` → 8002；
3. 关掉测试期的 8000/8002/8003 直连端口；按需打开 `server.auth.enabled`；
4. 备份 cron（`deploy\backup.sh` 每晚）+ 监控（UptimeRobot 探 `https://域名/xiaozhi/ota/`）；
5. DNS TTL 调短、旧环境保留几天做回滚。

---

## 附 A · 本机 IP 变了的教训（云上同样适用）

**症状**：设备连不上（`Ota: Failed to open HTTP connection` 反复重试；**且唤醒词都不注册**——启动流程卡住）。
**处置**：①固件 `CONFIG_OTA_URL` → 新地址，重编重烧 ②智控台 `server.websocket`/`server.ota` → 新地址 + 清缓存 ③**烧完固件要再烧一次资源包**。
**根治**：域名（Phase 6）或固定 IP。**云服务器换 IP 时照此办理。**

## 附 B · 迁移检查单（AI 逐项打勾）

- [ ] Phase 0 服务器到手，能 SSH
- [ ] Phase 1 初始化完成（docker/时区/ufw）
- [ ] Phase 2 `first-deploy.ps1` 跑完，4 容器 Up、`ai_agent` = 135、设备绑定在
- [ ] Phase 3 智控台参数改公网地址 + 清缓存 + 重启；`/xiaozhi/ota/` 返回公网 ws 地址
- [ ] Phase 3.5 固件 OTA 地址切到域名/新 IP，重编重烧 + 重烧资源包
- [ ] Phase 4 `sweep_variants.ps1` 135/135 PASS + 真机抽测通过
- [ ] Phase 5 演练一次备份/恢复/同步（改一个小配置并验证生效）
- [ ] 更新 `ESP-Spot玩偶_交接文档_20260926.md`（云端 IP/域名、访问方式、镜像版本）与记忆目录
