#!/bin/bash
# Java(manager-api) 真实可用性检查 —— web 容器 healthcheck 用
# 为什么不用 nginx(8002) 首页：Java 崩溃时 nginx 仍能返回 200，会误判健康（本地 2026-10-10 事故）。
# 这里直连容器内 Java 端口 127.0.0.1:8003 的 OTA 接口：
#   - Java 进程死掉 -> connection refused -> wget 非 0 -> unhealthy
#   - Java 活着但 OTA 配置读不出来（库/redis 挂了）-> 响应体不含 websocket -> unhealthy
# 正常响应体形如：OTA接口运行正常，websocket集群数量：1
set -u
BODY=$(wget -q -O - -T 4 http://127.0.0.1:8003/xiaozhi/ota/ 2>/dev/null)
rc=$?
[ "$rc" -eq 0 ] || exit 1
case "$BODY" in
  *websocket*) exit 0 ;;
esac
exit 1
