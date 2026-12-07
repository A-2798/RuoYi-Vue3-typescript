#!/bin/sh
set -e

# 官方 Nginx 镜像的环境变量替换逻辑
# 对所有 .template 文件执行环境变量替换

if [ -d /etc/nginx/templates ]; then
    for template in /etc/nginx/templates/*.template; do
        if [ -f "$template" ]; then
            # 获取目标文件名（移除 .template 后缀）
            target="/etc/nginx/conf.d/$(basename "$template" .template)"

            # 执行环境变量替换，只替换 NGINX_ENVSUBST_FILTER 指定的变量
            if [ -n "$NGINX_ENVSUBST_FILTER" ]; then
                envsubst "$NGINX_ENVSUBST_FILTER" < "$template" > "$target"
            else
                envsubst < "$template" > "$target"
            fi

            echo "Generated $target from $template"
        fi
    done
fi

# 执行 nginx 进程
exec nginx -g "daemon off;"
