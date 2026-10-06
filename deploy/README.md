# deploy · 云端部署与日常改配置（给用户看的简版）

> 这一套是为了**方便以后反复改配置**而做的：本地改 → 推云 → 重启，三步走完。
> 细节与技术背景见上一级目录的 `ESP-Spot玩偶_云端迁移执行方案.md`。

## 一次性：把栈搬到云端

```
1. 买一台服务器 → 照着 deploy\上云第一步_买服务器.md 点
   （腾讯云轻量 4核8G/不限流量 + Ubuntu 22.04 系统镜像 + 绑公钥 + 防火墙放 22/8000/8002/8003）

2. 本机导出：
   powershell -File C:\AITOY\deploy\export-local.ps1
   → 产物在 C:\AITOY\deploy\out\（含数据库、编排、配置、补丁、离线模型；57MB，约 1 分钟）

3. 一条命令上传 + 起栈（会打印 ai_agent 行数，应为 21）：
   powershell -File C:\AITOY\deploy\first-deploy.ps1 -Server <公网IP>
     先体检不上传：加 -OnlyCheck      不用 Vosk：加 -SkipModels

4. 智控台 http://<公网IP>:8002 →【参数管理】：
   server.websocket = ws://<公网IP>:8000/xiaozhi/v1/
   server.ota       = http://<公网IP>:8002/xiaozhi/ota/
   然后：bash /opt/xiaozhi/deploy/update.sh cache && bash /opt/xiaozhi/deploy/update.sh all

5. 自检（本机跑）：
   C:\AITOY\tools\loadtest> python device_sim.py --role santa --lang zh --clip wake.ogg --device-id d0:cf:13:31:64:4c --host <公网IP>
   期望：ASR 有文本、回复有音频
```

手动上传（不用 first-deploy.ps1 时）：`out\docker-compose.full.yml`、`out\db.sql` → `/opt/xiaozhi/`；
`out\data.config.yaml` → `/opt/xiaozhi/data/.config.yaml`（**注意改名**）；`out\patches\*.py` → `/opt/xiaozhi/patches/`；
`out\models\vosk-model-small-es-0.42\` → `/opt/xiaozhi/models/`；本目录 `01-init-server.sh`/`02-deploy-stack.sh`/`backup.sh`/`restore.sh`/`update.sh` → `/opt/xiaozhi/deploy/`。

## 日常：改配置（三种情况）

| 你要改什么 | 怎么做 |
|---|---|
| 角色人设 / 音色 / 对话语言 | **智控台网页**改（http://<IP>:8002 → 智能体管理）→ 存盘后跑 `bash deploy/update.sh cache`，必要时 `update.sh web` |
| 批量（重灌 135 个智能体、换 ASR 供应商等） | 本机改 SQL → 上传执行 → `update.sh cache`；改前先 `bash deploy/backup.sh` |
| 配置文件 / 补丁 / 离线模型 | 本地改好 → 本机跑 `powershell -File C:\AITOY\deploy\sync-to-cloud.ps1 -Server <IP> -What config`（或 `patches` / `models` / `all`），它会先让云端备份再推送并重启 |

## 出事了怎么回滚

```bash
bash /opt/xiaozhi/deploy/backup.sh                      # 先留一份现场
bash /opt/xiaozhi/deploy/restore.sh /opt/xiaozhi/backup/db-2026-09-23-1200.sql.gz   # 恢复某次备份
bash /opt/xiaozhi/deploy/update.sh pull                 # 镜像升级（升级前务必先备份+快照）
```

## 上云前先彩排一次导库（推荐）

```bash
bash /c/AITOY/deploy/verify-dump-import.sh
```

把 `out\db.sql` 灌进一个临时 MySQL 容器，与**本机正在跑的库**逐表比对行数和字段指纹
（21 智能体、设备绑定、242 音色、66 模型、47 参数）。一致就说明云端导库那一步是稳的；
跑完自动删临时容器，不碰本机那四个容器。（2026-09-23 实测：5 张表指纹全一致）

## 三条铁律

1. **永远不要 `docker compose down -v`** —— 会删掉 MySQL 数据卷（135 个智能体、设备绑定全没）。
2. **改了智控台里的模型/音色行，要清缓存**（`update.sh cache`）否则接口还返回旧值。
3. **固件里只写域名/别写死 IP**（迁移时只改 DNS，已出货的娃娃零重烧）。

## 两个已经踩过的坑（别再改回去）

- **db.sql 里中文变乱码**：用 PowerShell 变量接 `mysqldump` 输出时，PowerShell 会按控制台代码页(GBK)
  解码 UTF-8 字节，人设/智能体名/描述全毁。所以 `export-local.ps1` 现在**在容器里 dump、再用
  `docker cp` 取出来**（字节级不变），并带一道"中文自检"，坏了会直接报错而不是让你传上去。
- **.ps1 含中文必须存成 UTF-8 with BOM**：否则 PowerShell 5.1 按 GBK 读，中文引号/文字变乱码、
  脚本直接解析失败。本目录所有 .ps1 都已补 BOM；新写脚本后跑
  `powershell -File C:\AITOY\tools\ps1-bom-check.ps1` 自检（加 `-Fix` 自动补）。

## 密钥

部署用私钥在本机 `C:\AITOY\deploy\keys\aitoy_cloud`（RSA-4096；对应公钥要绑到云服务器上，
**腾讯轻量只收 OpenSSH RSA 格式公钥**，ed25519 会被判「公钥格式错误」）。
私钥**不外发、不入库**；`out\` 里含 API 密钥，同样只传自己的服务器。
