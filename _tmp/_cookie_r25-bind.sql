-- ===================================================================
--  ESP-Spot  cookie_r25 (圣诞饼干·姜饼人款) / zh
--  建行(ai_device) + 绑定(agent_id=ag_cookie_r25_zh) —— 幂等，可重复跑
--
--  用法：板子插上 -> 读出真实 MAC -> 把下面所有 <MAC> / <MAC_NOCOLON>
--        替换成真值 -> 粘进 mysql（或用 批量烧录_怎么用.md 里的 docker exec 形式）。
--
--  读 MAC（板子插着时唯一实现）：
--     powershell -NoProfile -ExecutionPolicy Bypass -File C:\AITOY\tools\find-board-mac.ps1
--  <MAC>          = 小写冒号写法，例 d0:cf:13:31:64:5a
--  <MAC_NOCOLON>  = 同一串去掉冒号，例 d0cf1331645a
--
--  正常路径根本不用跑这段：新板配网联网后，云端会**自动**给它建行，
--  flash-assets.bat 也会自动把 agent_id 切成 ag_<角色>_<语言>。
--  这一份是"自动那一步没成"时的兜底（手工建行 / 手工回绑 / 回读校验）。
--
--  ⚠ 关于 "NOT EXISTS 幂等"：MySQL 明令禁止在 INSERT 的子查询里引用
--    **正要插入的那张表**（错误 1093 / 文档：you cannot insert into a table
--    and select from the same table in a subquery）。所以
--        INSERT INTO ai_device (...) SELECT ... WHERE NOT EXISTS (SELECT 1 FROM ai_device ...)
--    这种一句写法在 MySQL 8 上会被拒。下面给两种等价且稳的幂等写法。
--
--  本文件纯 ASCII —— 直接 type / 复制粘贴都不会变成乱码。
-- ===================================================================

-- -------------------------------------------------------------------
-- 【推荐】一句到位：建行 + 绑定（幂等键 = ai_device.id 主键 dev_<MAC_NOCOLON>）
--   已经有这一行 -> 只把 agent_id 纠回 ag_cookie_r25_zh，不新增行、不动别的字段。
--   注：不用 ON DUPLICATE KEY UPDATE ... VALUES()（MySQL 8.0.20 起已弃用会告警），
--       直接写目标值。
-- -------------------------------------------------------------------
INSERT INTO ai_device (id, user_id, mac_address, board, alias, agent_id, app_version, auto_update, sort, create_date, update_date)
VALUES ('dev_<MAC_NOCOLON>', NULL, '<MAC>', 'esp-spot', NULL, 'ag_cookie_r25_zh', '2.0.5', 0, 0, NOW(), NOW())
ON DUPLICATE KEY UPDATE agent_id = 'ag_cookie_r25_zh', update_date = NOW();

-- -------------------------------------------------------------------
-- 【等价的两步式】想显式表达 "NOT EXISTS" 就分两条跑：
--   第 1 条只读 —— 返回 0 行(=这块板还没建行) 才跑第 2 条；
--   返回 1 行(=已有) 就跳过第 2 条，直接跑第 3 条回读。
-- -------------------------------------------------------------------
-- [1] 查有没有这一行（只读）
SELECT id, mac_address, board, agent_id FROM ai_device WHERE mac_address = '<MAC>';

-- [2] 没有才建行（纯 VALUES，不引用目标表的子查询 -> 一定合法）
INSERT INTO ai_device (id, user_id, mac_address, board, alias, agent_id, app_version, auto_update, sort, create_date, update_date)
VALUES ('dev_<MAC_NOCOLON>', NULL, '<MAC>', 'esp-spot', NULL, 'ag_cookie_r25_zh', '2.0.5', 0, 0, NOW(), NOW());

-- [3] 绑定 + 回读校验（回读必须是 ag_cookie_r25_zh）
UPDATE ai_device SET agent_id = 'ag_cookie_r25_zh', update_date = NOW() WHERE mac_address = '<MAC>';
SELECT id, mac_address, board, agent_id FROM ai_device WHERE mac_address = '<MAC>';

-- -------------------------------------------------------------------
-- 准备时的现场（2026-10-02 只读核对，供对照）：
--   ag_cookie_r25_zh 已在云端：ai_agent.id='ag_cookie_r25_zh'，名字 '圣诞饼干·姜饼人款·中文'，language='zh'
--   参照的小熊那行（同型号板）：ai_device.id='dev_d0cf133164f4' / mac_address='d0:cf:13:31:64:f4'
--                               / board='esp-spot' / alias=NULL / agent_id='ag_bear_r08_zh' / app_version='2.0.5'
--   本段注释尚未在本机执行过（只读查询除外）—— 板子插上、替换 MAC 后再跑。
-- -------------------------------------------------------------------
