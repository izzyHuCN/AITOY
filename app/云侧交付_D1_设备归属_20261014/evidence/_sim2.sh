#!/bin/bash
set -u
sudo -n docker exec -i xiaozhi-esp32-server-db sh -lc 'mysql -uroot -p"$MYSQL_ROOT_PASSWORD" --batch --raw xiaozhi_esp32_server' <<'EOSQL'
SELECT '@@@ S14b ai_agent columns' AS s;
SELECT COLUMN_NAME, COLUMN_TYPE FROM information_schema.COLUMNS WHERE TABLE_SCHEMA='xiaozhi_esp32_server' AND TABLE_NAME='ai_agent' ORDER BY ORDINAL_POSITION;
SELECT '@@@ S14c agent-level memory detail' AS s;
SELECT a.id, LENGTH(a.summary_memory) mem_len, (SELECT COUNT(*) FROM ai_device d WHERE d.agent_id = a.id) devices, (SELECT COUNT(DISTINCT h.mac_address) FROM ai_agent_chat_history h WHERE h.agent_id = a.id) macs_with_history FROM ai_agent a WHERE a.summary_memory IS NOT NULL AND a.summary_memory <> '' ORDER BY mem_len DESC;
SELECT '@@@ S17 agent chat history / device board distribution' AS s;
SELECT board, COUNT(*) c, SUM(agent_id IS NULL) agent_null, SUM(last_connected_at IS NULL) last_conn_null, MIN(last_connected_at) min_last, MAX(last_connected_at) max_last FROM ai_device GROUP BY board ORDER BY c DESC;
SELECT '@@@ S18 history rows with NULL mac (invisible to device routes)' AS s;
SELECT COUNT(*) rows_total, SUM(mac_address IS NULL) mac_null, SUM(session_id IS NULL) sess_null, COUNT(DISTINCT session_id) sessions FROM ai_agent_chat_history;
SELECT '@@@ S19 cross-device session access attempt (session of mac A queried under mac B)' AS s;
SELECT COUNT(*) AS rows_leaked FROM ai_agent_chat_history WHERE mac_address = 'aa:bb:cc:00:00:02' AND session_id = (SELECT session_id FROM ai_agent_chat_history WHERE mac_address = 'd0:cf:13:31:63:d4' ORDER BY created_at LIMIT 1);
SELECT '@@@ S20 session owner lookup' AS s;
SELECT h.session_id, h.mac_address, h.agent_id, COUNT(*) c FROM ai_agent_chat_history h WHERE h.session_id = (SELECT session_id FROM ai_agent_chat_history WHERE mac_address = 'd0:cf:13:31:63:d4' ORDER BY created_at LIMIT 1) GROUP BY h.session_id, h.mac_address, h.agent_id;
SELECT '@@@ S21 memory-enabled agents with devices (whose history feeds agent memory)' AS s;
SELECT a.id, a.mem_model_id, (SELECT COUNT(*) FROM ai_device d WHERE d.agent_id=a.id) devices, (SELECT COUNT(DISTINCT h.mac_address) FROM ai_agent_chat_history h WHERE h.agent_id=a.id) macs, LENGTH(COALESCE(a.summary_memory,'')) mem_len FROM ai_agent a WHERE a.mem_model_id NOT IN ('Memory_nomem') ORDER BY macs DESC;
SELECT '@@@ S22 device create/update time + id shape (mine ordering)' AS s;
SELECT id, LENGTH(id) id_len, mac_address, agent_id, create_date, update_date FROM ai_device ORDER BY create_date DESC, id DESC LIMIT 5;
SELECT '@@@ END2' AS s;

EOSQL
echo SIM2_EXIT=$?
