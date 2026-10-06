#!/usr/bin/env bash
# 云服务器初始化（Ubuntu 22.04/24.04，root 执行；可重复运行）
#   bash 01-init-server.sh
# 做完之后：把 deploy\out\ 里的内容放到 /opt/xiaozhi/，再 bash 02-deploy-stack.sh
set -euo pipefail

echo "== 1) 时区 =="
timedatectl set-timezone Asia/Shanghai
timedatectl | head -3

echo "== 2) 部署用户与目录 =="
# 注意：云厂商 Ubuntu 镜像自带 ubuntu 用户就是 uid 1000。直接 adduser --uid 1000 deploy
# 会因 UID 被占用而失败，set -e 会让整个初始化中止在第一行（已在腾讯轻量上核实）。
# 关键其实不是"必须有 deploy 用户"，而是 /opt/xiaozhi 归 uid 1000 所有（容器以 uid 1000 读写）。
if id -u deploy >/dev/null 2>&1; then
    echo "deploy 用户已存在，跳过创建"
elif getent passwd 1000 >/dev/null 2>&1; then
    echo "uid 1000 已被占用（镜像自带用户：$(getent passwd 1000 | cut -d: -f1)），跳过创建 deploy"
else
    adduser --disabled-password --gecos "" --uid 1000 deploy
fi
mkdir -p /opt/xiaozhi/{data,patches,models,uploadfile,backup,deploy}
chown -R 1000:1000 /opt/xiaozhi

echo "== 3) Docker =="
if command -v docker >/dev/null 2>&1; then
    echo "docker 已安装，跳过"
else
    # 先下载到文件、看一眼再用 root 执行（不要直接管道给 shell）
    # 若你的云厂商面板自带 Docker 应用，也可以直接在面板里一键安装
    curl -fsSL https://get.docker.com -o /tmp/get-docker.sh
    echo "已下载 /tmp/get-docker.sh（$(wc -c < /tmp/get-docker.sh) 字节）；如需人工检查可先 cat 它"
    sh /tmp/get-docker.sh
    rm -f /tmp/get-docker.sh
fi
# 实际登录用户（ubuntu/root/自建）也要进 docker 组，否则每天 docker 命令都要 sudo
# （sync-to-cloud.ps1 默认以 deploy 登录；若用别的用户，用 -User 显式指定）
id -u deploy >/dev/null 2>&1 && usermod -aG docker deploy
for u in $(awk -F: '$3>=1000 && $3<65534 {print $1}' /etc/passwd); do
    usermod -aG docker "$u" || true
done
docker --version
docker compose version

echo "== 4) 基础加固 =="
export DEBIAN_FRONTEND=noninteractive
apt-get update -qq
apt-get install -y -qq fail2ban unattended-upgrades ufw dos2unix >/dev/null
ufw allow 22/tcp
ufw allow 8000/tcp        # 设备语音通道（测试期直连；正式化后改走 443）
ufw allow 8002/tcp        # 智控台 + 设备签到（测试期直连）
ufw allow 8003/tcp        # 视觉/OTA 辅助
yes | ufw enable || true
ufw status | head -10

echo
echo "完成。下一步："
echo "  1) 把本机 deploy\\out\\ 里的文件放到 /opt/xiaozhi/（data.config.yaml 改名放 data/.config.yaml）"
echo "  2) bash /opt/xiaozhi/deploy/02-deploy-stack.sh"
