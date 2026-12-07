# 第一阶段只负责安装依赖和打包前端，最终镜像不会带上 Node 开发环境。
FROM node:22-alpine AS build
# 后续 COPY、RUN 命令都在 /app 目录下执行。
WORKDIR /app

# 先只复制依赖清单，依赖没变化时 Docker 可以复用缓存。
COPY package.json package-lock.json ./
# 按锁文件安装依赖，并保留构建需要的开发依赖。
RUN npm ci --include=dev

# 把项目源代码复制进构建容器。
COPY . .
# 使用生产环境配置生成 dist 前端静态文件。
RUN npm run build:prod

# 第二阶段使用官方 Nginx，只负责运行打包后的静态文件和接口代理。
FROM nginx:stable-alpine

# Rainbond 使用依赖组件的本地代理时，可通过 127.0.0.1:8080 访问后端。
# 使用其他内网连接方式时，在前端组件的环境变量中覆盖这两个值。
# 后端主机默认是前端容器自身的 127.0.0.1，端口默认 8080。
# 这两个值会被 Nginx 官方启动脚本替换进 default.conf.template。
# 只替换这两个变量，避免启动脚本误改 Nginx 自己的 $scheme 等变量。
ENV BACKEND_HOST=127.0.0.1 \
    BACKEND_PORT=8080 \
    NGINX_ENVSUBST_FILTER="^(BACKEND_HOST|BACKEND_PORT)$"

# 把 Nginx 配置模板放入官方镜像约定的模板目录。
# 容器启动时，官方入口脚本会生成 /etc/nginx/conf.d/default.conf。
COPY deploy/nginx/default.conf.template /etc/nginx/templates/default.conf.template
# 复制启动脚本，确保环境变量被正确替换。
COPY deploy/nginx/docker-entrypoint.sh /docker-entrypoint.sh
RUN chmod +x /docker-entrypoint.sh

# 只把第一阶段产出的 dist 文件复制到 Nginx 的网站根目录。
COPY --from=build /app/dist/ /usr/share/nginx/html/

# 复制 Rainbond 启动脚本，Rainbond 会优先查找并执行这个脚本
COPY deploy/nginx/start.sh /app/start.sh
RUN chmod +x /app/start.sh

# 声明容器提供 80 端口；真正映射到宿主机或平台端口由部署平台决定。
EXPOSE 80

# 使用启动脚本来处理环境变量替换和启动 Nginx。
CMD ["/app/start.sh"]
