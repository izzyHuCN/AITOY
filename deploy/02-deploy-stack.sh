#!/usr/bin/env bash
# 首次部署云端栈（在服务器上、root 或 deploy 执行）
# 前置：01-init-server.sh 已跑；deploy\out\ 的内容已放到 /opt/xiaozhi/
#   bash 02-deploy-stack.sh
#
# 门禁：库里已经有数据时**默认不导库**（db.sql 内含 DROP TABLE，重导会抹掉
# 智控台里改过的参数、密码、绑定）。确实要重导： IMPORT_DB=force bash 02-deploy-stack.sh
set -euo pipefail

ROOT=${ROOT:-/opt/xiaozhi}
cd "$ROOT"
# 数据库口令从容器环境变量读，不在脚本里写字面量；SQL 走 stdin（彻底避开引号地狱）
# --default-character-set=utf8mb4 不能少：漏了中文会变 '?'（交接文档坑 1）
DBQ() {
    local cname="$1" sql="$2"
    printf '%s' "$sql" | docker exec -i "$cname" sh -c 'mysql -uroot -p"$MYSQL_ROOT_PASSWORD" -N -B --default-character-set=utf8mb4' 2>/dev/null
}

echo "== 0) 检查素材齐不齐 =="
for f in docker-compose.full.yml data/.config.yaml \
         patches/REDACTED.py patches/REDACTED.py \
         patches/edge_tts_postprocess.py patches/voice_fx.json db.sql; do
    if [ -f "$f" ]; then echo "  [OK] $f"; else echo "  [缺] $f"; MISSING=1; fi
done
[ "${MISSING:-0}" = "1" ] && { echo "先把 deploy\\out\\ 的内容放齐再跑（注意 voice_fx.json：缺了云端会丢变调/回声）"; exit 2; }

echo "== 1) 换行符与属主（Windows 拷过来的文件必须处理）=="
dos2unix patches/*.py patches/*.json >/dev/null 2>&1 || true
chown -R 1000:1000 "$ROOT"

echo "== 2) 起栈 =="
docker compose -f docker-compose.full.yml up -d
sleep 25
docker compose -f docker-compose.full.yml ps
RUNNING=$(docker ps --filter "name=xiaozhi-esp32-server" --format '{{.Names}}' | wc -l | tr -d ' ')
echo "  运行中的容器 = $RUNNING （应为 4；不对就别往下看结论）"

echo "== 3) 等 MySQL 可连接 =="
OK=0
for i in $(seq 1 30); do
    if DBQ xiaozhi-esp32-server-db "SELECT 1" | grep -q 1; then OK=1; break; fi
    sleep 2
done
if [ "$OK" != "1" ]; then echo "  [失败] MySQL 30 次探测都不通：docker logs xiaozhi-esp32-server-db"; exit 3; fi
echo "  MySQL 已就绪"

AGENTS_BEFORE=$(DBQ xiaozhi-esp32-server-db "USE xiaozhi_esp32_server; SELECT COUNT(*) FROM ai_agent;" || true)
AGENTS_BEFORE=$(echo "${AGENTS_BEFORE:-0}" | tr -d '[:space:]')
[ -z "$AGENTS_BEFORE" ] && AGENTS_BEFORE=0

if [ "$AGENTS_BEFORE" != "0" ] && [ "${IMPORT_DB:-}" != "force" ]; then
    echo "== 4) 导库：跳过 =="
    echo "  !! 库里已有 $AGENTS_BEFORE 个 ai_agent，db.sql 会 DROP TABLE 重建 → 会抹掉智控台里改过的参数/密码/绑定"
    echo "     确实要重导：IMPORT_DB=force bash 02-deploy-stack.sh（先跑 deploy/backup.sh）"
else
    echo "== 4) 导入数据库（21 智能体 / 设备绑定 / 模型与音色配置）=="
    cat db.sql | docker exec -i xiaozhi-esp32-server-db sh -c 'mysql -uroot -p"$MYSQL_ROOT_PASSWORD" --default-character-set=utf8mb4'
fi

echo "== 5) 自检 =="
AGENTS=$(DBQ xiaozhi-esp32-server-db "USE xiaozhi_esp32_server; SELECT COUNT(*) FROM ai_agent;" | tr -d '[:space:]')
VOICES=$(DBQ xiaozhi-esp32-server-db "USE xiaozhi_esp32_server; SELECT COUNT(*) FROM ai_tts_voice;" | tr -d '[:space:]')
DEVICE=$(DBQ xiaozhi-esp32-server-db "USE xiaozhi_esp32_server; SELECT CONCAT(mac_address,' -> ',agent_id) FROM ai_device;" | tr -d '\r' | paste -sd'|' -)
echo "  ai_agent = $AGENTS （应为 21）"
echo "  ai_tts_voice = $VOICES"
echo "  ai_device: ${DEVICE:-（空）}"

echo "== 6) 安装 deploy 脚本（备份/更新/恢复）=="
mkdir -p "$ROOT/deploy"
chmod +x "$ROOT"/deploy/*.sh 2>/dev/null || true

echo
echo "完成。接下来："
echo "  1) 改云端地址（最省事：本机跑 powershell -File C:\\AITOY\\deploy\\set-cloud-address.ps1 -Server <公网IP>）"
echo "     或手工在智控台【参数管理】改：server.websocket = ws://<公网IP>:8000/xiaozhi/v1/"
echo "                                      server.ota       = http://<公网IP>:8002/xiaozhi/ota/"
echo "  2) bash deploy/update.sh cache && bash deploy/update.sh all"
echo "  3) 自检：curl http://<公网IP>:8002/xiaozhi/ota/ -H 'device-id: <板子MAC>'  → websocket.url 是公网地址"
