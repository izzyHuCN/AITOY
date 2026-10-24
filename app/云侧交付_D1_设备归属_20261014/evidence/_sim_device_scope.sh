#!/bin/bash
set -u
sudo -n docker exec -i xiaozhi-esp32-server-db sh -lc 'mysql -uroot -p"$MYSQL_ROOT_PASSWORD" --batch --raw xiaozhi_esp32_server' <<'EOSQL'
SELECT '@@@ S1 field-shape ai_device' AS s;
SELECT COUNT(*) AS devices, COUNT(DISTINCT mac_address) AS distinct_mac, COUNT(DISTINCT user_id) AS users, SUM(agent_id IS NULL) AS agent_null, SUM(alias IS NULL OR alias='') AS alias_empty FROM ai_device;
SELECT '@@@ S2 mac format samples' AS s;
SELECT mac_address, LENGTH(mac_address) len, mac_address = LOWER(mac_address) is_lower, user_id, agent_id FROM ai_device ORDER BY create_date LIMIT 20;
SELECT '@@@ S3 mac uniqueness / duplicate ownership' AS s;
SELECT mac_address, COUNT(*) c, COUNT(DISTINCT user_id) u FROM ai_device GROUP BY mac_address HAVING c > 1;
SELECT '@@@ S4 history mac format vs device mac' AS s;
SELECT h.mac_address, LENGTH(h.mac_address) len, h.mac_address = LOWER(h.mac_address) is_lower, COUNT(*) rows_, COUNT(DISTINCT h.session_id) sess,
 (SELECT COUNT(*) FROM ai_device d WHERE d.mac_address = h.mac_address) AS matched_device,
 (SELECT COUNT(*) FROM ai_device d WHERE LOWER(d.mac_address) = LOWER(h.mac_address)) AS matched_device_ci
FROM ai_agent_chat_history h GROUP BY h.mac_address ORDER BY rows_ DESC LIMIT 25;
SELECT '@@@ S5 histories with no device row (unbound/unknown mac)' AS s;
SELECT h.mac_address, COUNT(*) rows_, COUNT(DISTINCT h.session_id) sess, MIN(h.created_at) first_at, MAX(h.created_at) last_at
FROM ai_agent_chat_history h LEFT JOIN ai_device d ON d.mac_address = h.mac_address
WHERE d.id IS NULL GROUP BY h.mac_address ORDER BY rows_ DESC LIMIT 20;
SELECT '@@@ S6 one mac across multiple agents (language switch evidence)' AS s;
SELECT mac_address, COUNT(DISTINCT agent_id) agents, GROUP_CONCAT(DISTINCT agent_id ORDER BY agent_id) agent_ids, COUNT(DISTINCT session_id) sess, COUNT(*) rows_
FROM ai_agent_chat_history GROUP BY mac_address HAVING agents > 1 ORDER BY agents DESC, rows_ DESC LIMIT 20;
SELECT '@@@ S7 session spanning multiple mac/agent' AS s;
SELECT session_id, COUNT(DISTINCT mac_address) macs, COUNT(DISTINCT agent_id) agents FROM ai_agent_chat_history GROUP BY session_id HAVING macs > 1 OR agents > 1 LIMIT 20;
SELECT '@@@ S8 mine simulation for real owner (user 2102406302298660866)' AS s;
SELECT COUNT(*) AS total, SUM(agent_id IS NULL) AS agent_null FROM ai_device WHERE user_id = 2102406302298660866;
SELECT '@@@ S9 mine simulation for synthetic other user (9999999999999999999)' AS s;
SELECT COUNT(*) AS total FROM ai_device WHERE user_id = 9999999999999999999;
SELECT '@@@ S10 cross-user mac access attempt (mac of real owner, filter by other user)' AS s;
SELECT COUNT(*) AS rows_for_other_user FROM ai_device WHERE user_id = 9999999999999999999 AND mac_address IN ('d0:cf:13:31:63:d4','28:84:85:85:85:85');
SELECT '@@@ S11 sessions per device (top 12 by rows)' AS s;
SELECT h.mac_address, COUNT(DISTINCT h.session_id) sess, COUNT(*) rows_, COUNT(DISTINCT h.agent_id) agents FROM ai_agent_chat_history h GROUP BY h.mac_address ORDER BY rows_ DESC LIMIT 12;
SELECT '@@@ S12 session->mac unique check (rows per session/mac)' AS s;
SELECT COUNT(*) AS sessions, SUM(macs = 1) AS single_mac_sessions, SUM(macs > 1) AS multi_mac_sessions FROM (SELECT session_id, COUNT(DISTINCT mac_address) macs FROM ai_agent_chat_history GROUP BY session_id) t;
SELECT '@@@ S13 agent.user_id state + memory model distribution' AS s;
SELECT COUNT(*) agents, SUM(user_id IS NULL) user_null, SUM(summary_memory IS NOT NULL AND summary_memory <> '') mem_nonempty FROM ai_agent;
SELECT mem_model_id, COUNT(*) c FROM ai_agent GROUP BY mem_model_id ORDER BY c DESC LIMIT 15;
SELECT '@@@ S14 agent-level memory non-empty detail (agent, devices sharing it)' AS s;
SELECT a.agent_id, LENGTH(a.summary_memory) mem_len, (SELECT COUNT(*) FROM ai_device d WHERE d.agent_id = a.agent_id) devices, (SELECT COUNT(DISTINCT h.mac_address) FROM ai_agent_chat_history h WHERE h.agent_id = a.agent_id) macs_with_history FROM ai_agent a WHERE a.summary_memory IS NOT NULL AND a.summary_memory <> '' LIMIT 10;
SELECT '@@@ S15 device rows detail for mine response (all 17)' AS s;
SELECT id, mac_address, agent_id, alias, board, app_version, last_connected_at, create_date, user_id FROM ai_device ORDER BY create_date DESC, id DESC;
SELECT '@@@ S16 chat_title coverage' AS s;
SELECT COUNT(*) titles, COUNT(DISTINCT session_id) sessions_with_title FROM ai_agent_chat_title;
SELECT '@@@ END' AS s;
EOSQL
echo SIM_EXIT=$?
