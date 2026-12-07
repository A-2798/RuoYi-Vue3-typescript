#!/bin/sh
# 这个脚本是 Rainbond 启动容器时会执行的脚本
# 在启动 nginx 之前进行环境变量替换

set -e

echo "=== Rainbond Nginx Startup Script ==="
echo "BACKEND_HOST=${BACKEND_HOST:-127.0.0.1}"
echo "BACKEND_PORT=${BACKEND_PORT:-8080}"

# 执行 docker-entrypoint.sh 中的环境变量替换逻辑
exec /docker-entrypoint.sh
