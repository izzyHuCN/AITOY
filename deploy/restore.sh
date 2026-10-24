#!/usr/bin/env bash
# 从备份恢复智控台数据库（覆盖当前数据！恢复前会再自动备份一次当前状态）
#   /opt/xiaozhi/deploy/restore.sh /opt/xiaozhi/backup/db-2026-09-23-1200.sql.gz
set -euo pipefail

ROOT=${ROOT:-/opt/xiaozhi}
# 口令/库名真源 = $ROOT/.env（deploy\.env → export-local.ps1 → out\.env → 服务器）
ENV_FILE=${ENV_FILE:-"$ROOT/.env"}
if [ -f "$ENV_FILE" ]; then set -a; . "$ENV_FILE"; set +a; fi
DB_NAME=${AITOY_DB_NAME:-xiaozhi_esp32_server}
DB_PW=${AITOY_DB_PASSWORD:REDACTED}
REDIS_PW=${AITOY_REDIS_PASSWORD:-REDACTED}
FILE=${1:-}
if [ -z "$FILE" ] || [ ! -f "$FILE" ]; then
    echo "用法: restore.sh <备份文件.sql.gz>"
    echo "可用备份："
    ls -1t "$ROOT"/backup/db-*.sql.gz 2>/dev/null | head -5 || echo "  （还没有备份）"
    exit 2
fi

echo "先备份当前状态，避免恢复错了没法回头..."
"$ROOT/deploy/backup.sh"

echo "恢复 $FILE ..."
gunzip -c "$FILE" | docker exec -i xiaozhi-esp32-server-db \
    mysql -uroot -p"$DB_PW" --default-character-set=utf8mb4

echo "清掉智控台配置缓存并重启..."
docker exec xiaozhi-esp32-server-redis redis-cli -a "$REDIS_PW" --no-auth-warning DEL server:config sys:params >/dev/null 2>&1 || true
cd "$ROOT" && docker compose -f docker-compose.full.yml restart xiaozhi-esp32-server-web xiaozhi-esp32-server
echo "恢复完成。自检：docker exec xiaozhi-esp32-server-db mysql -uroot -p\"\$DB_PW\" -N -e \"USE $DB_NAME; SELECT COUNT(*) FROM ai_agent;\""
echo "          ↑ 拿这个数与 docs\\STATUS.md 的现役数核对（数写死在文档里，不写死在脚本里）"
