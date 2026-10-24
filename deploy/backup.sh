#!/usr/bin/env bash
# 备份智控台数据库（20 秒级；改配置前、升级镜像前、每晚 cron 都跑一次）
#   /opt/xiaozhi/deploy/backup.sh            -> /opt/xiaozhi/backup/db-YYYY-mm-dd-HHMM.sql.gz
#   保留最近 14 份，自动清理更早的
set -euo pipefail

ROOT=${ROOT:-/opt/xiaozhi}
DIR="$ROOT/backup"
mkdir -p "$DIR"
STAMP=$(date +%F-%H%M)
OUT="$DIR/db-$STAMP.sql.gz"

# 口令/库名真源 = $ROOT/.env（deploy\.env 经 export-local.ps1 → out\.env → 服务器 /opt/xiaozhi/.env）。
# 没有 .env 时退回旧字面量：少一个文件不会让备份跑不动。
ENV_FILE=${ENV_FILE:-"$ROOT/.env"}
if [ -f "$ENV_FILE" ]; then set -a; . "$ENV_FILE"; set +a; fi
DB_NAME=${AITOY_DB_NAME:-xiaozhi_esp32_server}
DB_PW=${AITOY_DB_PASSWORD:REDACTED}

docker exec xiaozhi-esp32-server-db \
  mysqldump -uroot -p"$DB_PW" --single-transaction --default-character-set=utf8mb4 \
  --databases "$DB_NAME" 2>/dev/null | gzip > "$OUT"

SIZE=$(du -h "$OUT" | cut -f1)
echo "备份完成: $OUT ($SIZE)"

# 只留最近 14 份
ls -1t "$DIR"/db-*.sql.gz 2>/dev/null | tail -n +15 | xargs -r rm -f
echo "现有备份: $(ls -1 "$DIR"/db-*.sql.gz 2>/dev/null | wc -l) 份"
