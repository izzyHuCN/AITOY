#!/bin/bash
# 语音服务(app.py) 健康检查 —— server 容器 healthcheck 用
# 8000=设备 WebSocket 主端口，8003=内置 HTTP(视觉接口)。两个端口都监听才算进入服务状态；
# app.py 初始化失败（例如取不到 /config/server-base）时会退出，端口随即消失 -> unhealthy。
set -u
exec 3<>/dev/tcp/127.0.0.1/8000 || exit 1
exec 4<>/dev/tcp/127.0.0.1/8003 || exit 1
exit 0
