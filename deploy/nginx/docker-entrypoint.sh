#!/bin/sh
set -e

echo "Starting nginx with environment variable substitution..."
echo "BACKEND_HOST=${BACKEND_HOST}"
echo "BACKEND_PORT=${BACKEND_PORT}"

# 官方 Nginx 镜像的环境变量替换逻辑
# 对所有 .template 文件执行环境变量替换

if [ -d /etc/nginx/templates ]; then
    for template in /etc/nginx/templates/*.template; do
        if [ -f "$template" ]; then
            # 获取目标文件名（移除 .template 后缀）
            target="/etc/nginx/conf.d/$(basename "$template" .template)"

            echo "Processing template: $template → $target"

            # 执行环境变量替换，只替换 NGINX_ENVSUBST_FILTER 指定的变量
            if [ -n "$NGINX_ENVSUBST_FILTER" ]; then
                envsubst "$NGINX_ENVSUBST_FILTER" < "$template" > "$target"
            else
                envsubst < "$template" > "$target"
            fi

            echo "Generated $target"

            # 验证生成的配置是否正确
            if grep -q "BACKEND_HOST\|BACKEND_PORT" "$target" 2>/dev/null; then
                echo "WARNING: Configuration still contains unsubstituted variables!"
                cat "$target"
                exit 1
            fi
        fi
    done
else
    echo "ERROR: /etc/nginx/templates directory not found!"
    exit 1
fi

echo "Verifying generated configuration..."
if [ -f /etc/nginx/conf.d/default.conf ]; then
    echo "Configuration file generated successfully"
    cat /etc/nginx/conf.d/default.conf
else
    echo "ERROR: Failed to generate configuration file"
    exit 1
fi

echo "Starting nginx..."
# 执行 nginx 进程
exec nginx -g "daemon off;"
