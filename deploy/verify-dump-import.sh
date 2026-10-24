#!/usr/bin/env bash
# 导出件体检：把 deploy/out/db.sql 灌进一个**临时** MySQL 容器，和本机在跑的库逐项比对。
# 这就是 Phase 2.3（云端导库）的彩排——先在本机证明"这个 db.sql 导进去是完整的"。
#
#   bash /c/AITOY/deploy/verify-dump-import.sh
#
# 只读本机库；临时容器名叫 aitoy-dbtest，跑完自动删。不会碰 xiaozhi-esp32-server-* 那四个容器。
set -euo pipefail

SQL="/c/AITOY/deploy/out/db.sql"
SRC="xiaozhi-esp32-server-db"
TMP="aitoy-dbtest"
PW="REDACTED"
DB="xiaozhi_esp32_server"

[ -f "$SQL" ] || { echo "缺 $SQL：先跑 export-local.ps1"; exit 1; }
docker ps --format '{{.Names}}' | grep -qx "$SRC" || { echo "本机栈没在跑（缺 $SRC）"; exit 1; }

# 比对用的指纹：行数 + 关键字段的 MD5（中文/人设是否一字不差全看这个）
FINGERPRINT="SET SESSION group_concat_max_len=1073741824;
SELECT 'ai_agent', COUNT(*), MD5(GROUP_CONCAT(CONCAT_WS(':', agent_code, agent_name, system_prompt, tts_voice_id) ORDER BY agent_code SEPARATOR '|')) FROM ai_agent;
SELECT 'ai_device', COUNT(*), MD5(GROUP_CONCAT(CONCAT_WS(':', mac_address, agent_id) ORDER BY mac_address SEPARATOR '|')) FROM ai_device;
SELECT 'ai_tts_voice', COUNT(*), MD5(GROUP_CONCAT(id ORDER BY id SEPARATOR ',')) FROM ai_tts_voice;
SELECT 'ai_model_config', COUNT(*), MD5(GROUP_CONCAT(CONCAT_WS(':', id, IFNULL(model_code,'')) ORDER BY id SEPARATOR '|')) FROM ai_model_config;
SELECT 'sys_params', COUNT(*), MD5(GROUP_CONCAT(CONCAT_WS(':', id, param_code, IFNULL(param_value,'')) ORDER BY id SEPARATOR '|')) FROM sys_params;"

q() { docker exec -i "$1" mysql -uroot -p"$PW" -N --default-character-set=utf8mb4 "$DB" -e "$FINGERPRINT" 2>/dev/null; }

echo "== 1) 起临时 MySQL（不映射端口，纯本地验证）=="
docker rm -f "$TMP" >/dev/null 2>&1 || true
docker run -d --name "$TMP" -e MYSQL_ROOT_PASSWORD="$PW" -e MYSQL_DATABASE="$DB" \
    mysql:8.0 --character-set-server=utf8mb4 --collation-server=utf8mb4_unicode_ci >/dev/null

echo "== 2) 等它可连接 =="
for i in $(seq 1 40); do
    if docker exec "$TMP" mysql -uroot -p"$PW" -e "SELECT 1" >/dev/null 2>&1; then break; fi
    sleep 2
    [ "$i" = "40" ] && { echo "临时库起不来"; docker rm -f "$TMP" >/dev/null; exit 1; }
done

echo "== 3) 导入 db.sql（这就是云端要跑的那一步）=="
docker exec -i "$TMP" mysql -uroot -p"$PW" --default-character-set=utf8mb4 < "$SQL"
echo "   导入完成"

echo "== 4) 逐项比对（本机在跑的库  vs  db.sql 导进去的库）=="
A=$(q "$SRC"); B=$(q "$TMP")
if [ "$A" = "$B" ]; then
    echo "$A" | while IFS=$'\t' read -r t n md5; do
        printf '   ✓ %-16s 行数=%-6s 指纹=%s\n' "$t" "$n" "${md5:0:12}..."
    done
    echo
    echo "结论：db.sql 与本机库**完全一致** → 云端导库可以放心跑"
else
    echo "本机库："; echo "$A"
    echo "导入后："; echo "$B"
    echo "结论：不一致，先别上云（把上面两段发我）"
    docker rm -f "$TMP" >/dev/null; exit 2
fi

echo "== 5) 清理临时容器 =="
docker rm -f "$TMP" >/dev/null
echo "已删除 $TMP（本机那四个容器没动过）"
