#!/bin/bash
# web 容器入口（云端版，挂载覆盖镜像自带 /start.sh）     2026-10-10 DeepSeek 迁移
# 动机（本地 2026-10-10 15:55 事故）：镜像自带 start.sh 把 Java 放到后台、nginx 前台保活。
# Java 抢跑连库失败退出后，容器状态仍是 Up、只有 nginx 在跑，8002 上所有 /xiaozhi/* 返回 502，
# 语音服务随之崩溃循环 141 次。本脚本给 Java 加守护循环：
#   1) Java 退出（无论何因）5 秒后自动重启；
#   2) 每次启停都往 stdout 写带时间戳的 supervisor 行，docker logs 可取证；
#   3) nginx 仍然前台保活（容器生命周期语义不变）。
# Java 命令行与镜像 /start.sh 逐字一致，仅保留 --server.port=8003。
set -u

start_java() {
  java -jar /app/xiaozhi-esp32-api.jar \
    --server.port=8003 \
    --spring.datasource.druid.url="${SPRING_DATASOURCE_DRUID_URL}" \
    --spring.datasource.druid.username="${SPRING_DATASOURCE_DRUID_USERNAME}" \
    --spring.datasource.druid.password="REDACTED" \
    --spring.data.redis.host="${SPRING_DATA_REDIS_HOST}" \
    --spring.data.redis.password="REDACTED" \
    --spring.data.redis.port="${SPRING_DATA_REDIS_PORT}"
}

(
  n=0
  while true; do
    n=$((n+1))
    echo "[supervisor] $(date -Is) java start attempt #$n"
    start_java &
    jpid=$!
    wait "$jpid"
    rc=$?
    echo "[supervisor] $(date -Is) java exited rc=$rc (attempt #$n), restart in 5s"
    sleep 5
  done
) &

echo "[supervisor] $(date -Is) nginx starting"
exec nginx -g 'daemon off;'
