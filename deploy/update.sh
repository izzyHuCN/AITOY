#!/usr/bin/env bash
# 更新/重启云端栈
#   ./update.sh              拉配置 + 重启语音服务与智控台（配置改动后的标准动作）
#   ./update.sh server       只重启语音服务
#   ./update.sh web          只重启智控台（改了智能体/音色后）
#   ./update.sh cache        只清 Redis 配置缓存（改了模型/音色行但不想重启时）
#   ./update.sh pull         拉取新镜像并重建（升级前先跑 backup.sh！）
set -euo pipefail

ROOT=${ROOT:-/opt/xiaozhi}
cd "$ROOT"
CMD=${1:-all}

case "$CMD" in
  server)
    docker compose -f docker-compose.full.yml restart xiaozhi-esp32-server
    ;;
  web)
    docker compose -f docker-compose.full.yml restart xiaozhi-esp32-server-web
    ;;
  cache)
    # 口令从编排文件里读，不再在脚本里写死（容器内没有 REDIS_PASSWORD 环境变量）
    RPW=$(grep -m1 -o 'requirepass [^ ]*' docker-compose.full.yml | cut -d' ' -f2)
    RCLI="docker exec xiaozhi-esp32-server-redis redis-cli -a $RPW --no-auth-warning"
    $RCLI DEL server:config sys:params >/dev/null 2>&1 || true
    # 音色行改过必须清 timbre:details:*，否则接口仍返回旧音色
    for pat in 'model:data:*' 'timbre:details:*'; do
      for k in $($RCLI KEYS "$pat" 2>/dev/null); do
        $RCLI DEL "$k" >/dev/null 2>&1 || true
      done
    done
    echo "缓存已清（server:config / sys:params / model:data:* / timbre:details:*；改模型/音色后通常还需要把对应容器重启一次）"
    ;;
  pull)
    echo "⚠️ 升级前请确认已跑过 deploy/backup.sh 与云厂商快照"
    docker compose -f docker-compose.full.yml pull
    docker compose -f docker-compose.full.yml up -d
    ;;
  all)
    docker compose -f docker-compose.full.yml restart xiaozhi-esp32-server xiaozhi-esp32-server-web
    ;;
  *)
    echo "用法: update.sh [all|server|web|cache|pull]"; exit 2;;
esac

echo "--- 当前状态 ---"
docker compose -f docker-compose.full.yml ps
