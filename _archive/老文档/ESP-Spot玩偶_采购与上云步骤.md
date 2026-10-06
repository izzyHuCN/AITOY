# ESP-Spot 玩偶 · 采购与上云步骤（照着做的一步步单子）

> 用途：等你决定买机器时，从"下单"到"设备连上云端并压测"的完整操作序列。
> 配套：`ESP-Spot玩偶_云端服务器选型与迁移方案.md`（选型与 13 步迁移细节）、
> `ESP-Spot玩偶_十万台架构设计.md`（上规模拓扑与容量模型）、`ESP-Spot玩偶_自建侧完整版说明.md`（智控台）
> 本单子已**更正**原迁移文档里的一处错误（见 §6）并纳入本次实测结论。

---

## 阶段 0 · 先定四件事（半天，不用买任何东西）

| 决策 | 建议 | 影响 |
|---|---|---|
| ① 区域 | **香港节点先起步**（免备案），同期办企业备案 | 大陆节点：延迟最低但要备案 1~20 个工作日 |
| ② 线路 | 线路 A（小智官方）供演示；**线路 B（自建）供量产** | 量产成本与可控性都在 B |
| ③ 规格档 | 试产 **2核4G / 不限流量 / 200M 峰值**（约 65 元/月） | 轻量套餐**只能升不能降**，一开始就选高带宽那一档 |
| ④ 域名 | **现在就买**（如 `doll.yourdomain.com`），固件里**只写域名不写 IP** | 以后换云/换节点只改 DNS，**已出货的娃娃零重烧** |

> ⚠️ 硬约束：**固件里永远不写 IP**。写域名，迁移时改 DNS 即可。

---

## 阶段 1 · 采购（1 小时）

1. **买域名**（腾讯云/阿里云均可）+ 完成实名。
2. **买服务器**：轻量应用服务器 **2核4G、200M 峰值、不限流量**（试产档）。
3. **买火山语音并发**：控制台 → 语音合成/识别 → 买 **100 并发档（¥30 起）**。
   *免费档只有 2 并发，实测 4 台设备同时说话就有 2 台失败——**这是第一个墙，比服务器先到***。
4. **安全组**：入站只放 **22（限你办公 IP）+ 443**；**不要放** 8000/8002/8003/3306/6379。
   （腾讯云轻量防火墙默认开了 8002 等端口，记得手动关掉。）

---

## 阶段 2 · 服务器初始化（30 分钟，复制粘贴）

```bash
# 用 root 首次登录后
adduser --uid 1000 deploy && usermod -aG sudo,docker deploy     # 1) 部署账号
mkdir -p /opt/xiaozhi/{data,patches,bin,uploadfile} && chown -R 1000:1000 /opt/xiaozhi
timedatectl set-timezone Asia/Shanghai                          # 2) 时区（否则控制台时间差 8 小时）

# 3) 安装 Docker（官方脚本）
curl -fsSL https://get.docker.com | sh
usermod -aG docker deploy

# 4) 基础加固
apt update && apt install -y fail2ban unattended-upgrades ufw dos2unix
sed -i 's/^#\?PasswordAuthentication.*/PasswordAuthentication no/' /etc/ssh/sshd_config
systemctl restart ssh
ufw allow 22/tcp && ufw allow 443/tcp && ufw --force enable
```

---

## 阶段 3 · 部署语音服务（30 分钟）

```bash
su - deploy && cd /opt/xiaozhi

# 1) 上传 compose、data/.config.yaml、patches/*.py（用 scp 或 git 私库；密钥不进 git）
# 2) 关键三件套：换行符、属主、时区
dos2unix patches/*.py
chown -R 1000:1000 /opt/xiaozhi/data
grep -n "TZ=" docker-compose.yml      # 改成 Asia/Shanghai

# 3) 镜像钉版本（别用 xxx_latest！否则新服务器可能启动到未验证的构建）
docker compose pull
docker inspect --format '{{index .RepoDigests 0}}' <image>   # 记下 digest，写进 compose

# 4) 改设备可见地址（这两行是"本机好、云上不通"的头号原因）
#    server.websocket     : wss://doll.你的域名/xiaozhi/v1/
#    server.vision_explain: https://doll.你的域名/mcp/vision/explain   ← 同时决定 OTA 固件下载地址前缀
#    enable_websocket_ping: true                                       ← 云上 NAT/LB 会静默断空闲连接

docker compose up -d && docker logs -f xiaozhi-esp32-server
```

> 要不要一起上**智控台（完整版）**？上云时建议直接按完整版部署（`docker-compose.full.yml`），
> 这样"一玩偶一人设 + 设备管理"一起就有；做法见 `ESP-Spot玩偶_自建侧完整版说明.md`。

---

## 阶段 4 · nginx + TLS（30 分钟）

```nginx
# /etc/nginx/conf.d/xiaozhi.conf
server {
    listen 443 ssl;
    server_name doll.你的域名;
    ssl_certificate     /etc/letsencrypt/live/doll.你的域名/fullchain.pem;
    ssl_certificate_key /etc/letsencrypt/live/doll.你的域名/privkey.pem;

    location /xiaozhi/v1/  { proxy_pass http://127.0.0.1:8000; proxy_http_version 1.1;
                             proxy_set_header Upgrade $http_upgrade; proxy_set_header Connection "upgrade";
                             proxy_read_timeout 3600s; }
    location /xiaozhi/ota/ { proxy_pass http://127.0.0.1:8003; }
    location /mcp/         { proxy_pass http://127.0.0.1:8003; }
    limit_conn perip 20;          # 一个家庭 NAT 后面可能有多台娃娃，别卡太死
}
```

证书用 `acme.sh --issue --dns dns_tencent -d doll.你的域名`（DNS 验证，**不用开 80**，90 天自动续期）。

---

## 阶段 5 · 验证（1 小时，缺一不可）

```bash
# ① 外网访问 OTA，确认它下发给设备的就是你的域名地址
curl https://doll.你的域名/xiaozhi/ota/
# ② 用模拟设备压一遍（不需要板子）
cd /opt/xiaozhi/loadtest && python run_load.py --host doll.你的域名 --devices 10 --turns 2
# ③ 量 ASR 上行流量（决定带宽账单）：一台设备说话 10 分钟，看 docker stats NET I/O
docker stats xiaozhi-esp32-server
# ④ 真机：把一台测试娃娃的 OTA 地址指到域名（改 CONFIG_OTA_URL 重烧，或改 DNS），
#    确认开机日志 OTA server in use: https://doll.你的域名/...
```

**验收标志**：`voice pack 10/10`、`CustomWakeWord: Command: ...`、一问一答正常、服务器日志无 401。

---

## 阶段 6 · 切换与回滚（当天）

1. DNS TTL 提前改成 **60 秒**，切换窗口只有几分钟；
2. 先把 1~2 台设备指到新地址试跑一晚；
3. 正常再全量；**旧服务器保留 3~7 天**做回滚；
4. 回滚 = 把 DNS 指回旧地址（所以固件里只写域名这件事，价值就在这里）。

---

## 阶段 7 · 备份与监控（1 小时，之后交给 cron）

```bash
# 每晚备份 MySQL（智控台数据）——逻辑导出，utf8mb4
mysqldump --single-transaction --default-character-set=utf8mb4 -uroot -p xiaozhi_esp32_server | gzip > /opt/backup/db-$(date +%F).sql.gz
# 配置备份：data/.config.yaml + compose + patches（进私有 git，密钥用环境变量或加密后再入库）
# 快照：每次升级镜像前打一次磁盘快照
```

监控三件套：**UptimeRobot**（免费，监控 `https://域名/xiaozhi/ota/`，端到端）+ 云监控告警
（**出流量接近套餐峰值**、**CPU 连续 10 分钟 >80%**）+ 火山控制台的**并发/错误率**。

---

## 阶段 8 · 上规模（到十万台，见架构文档 §4/§5）

1. 应用实例 8~40 台 + **4 层负载均衡 + 按 device-id 一致性哈希粘性路由**；
2. 服务器放**火山同地域**（省掉服务器→豆包那一跳约 108 TB/月的流量账）；
3. MySQL/Redis 换**托管服务**（多可用区）；
4. 固件分发走**对象存储 + CDN**（把 `server.vision_explain` 前缀指到 CDN 域名即可）；
5. 节日弹性：镜像 + 配置版本化，新实例 3 分钟上线，节后缩容。

---

## 6. 本次更正与提醒

| 项 | 说明 |
|---|---|
| ⚠️ 设备地址有两个地方要配 | **单服务（本地配置）模式**：只有 `server.websocket` + `server.vision_explain` 生效（`server.ota` 在 Python 的 `.config.yaml` 里确实不被读取）。**完整版（智控台）模式**：设备的签到地址由智控台负责，必须去智控台【参数管理】设 `server.ota`（否则 OTA 接口回"缺少 ota 地址"）与 `server.websocket`；此时 Python 侧不再提供 OTA 路由（上游设计如此） |
| ⚠️ 并发配额 | 火山免费档 **2 并发**（实测 4 台设备就会失败一半）→ 一定要先买 100 并发档再压测 |
| ⚠️ 音色授权 | 智控台目录里有 ≠ 火山已开通：实测英文音色 `en_male_tim_*` 0 字节，西语 `mx_male_marcelo_*` 正常 |
| ⚠️ `docker compose down -v` | 会删 MySQL 数据卷（智控台的智能体/设备/绑定全没），只用 `down` |
| ⚠️ 西语 ASR | 流式 2.0 只支持中英文（多语种模式实测也不行）→ 西语产品要换 ASR 通道或改交互定义 |
| ⚠️ 密钥 | `.config.yaml` 含火山/DeepSeek 密钥；上云用环境变量注入或加密后再入库，**永不进 git** |
