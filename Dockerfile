FROM node:22-alpine AS build
WORKDIR /app

COPY package.json package-lock.json ./
RUN npm ci --include=dev

COPY . .
RUN npm run build:prod

FROM nginx:stable-alpine

# Rainbond 使用依赖组件的本地代理时，可通过 127.0.0.1:8080 访问后端。
# 使用其他内网连接方式时，在前端组件的环境变量中覆盖这两个值。
ENV BACKEND_HOST=127.0.0.1 \
    BACKEND_PORT=8080 \
    NGINX_ENVSUBST_FILTER="^(BACKEND_HOST|BACKEND_PORT)$"

COPY deploy/nginx/default.conf.template /etc/nginx/templates/default.conf.template
COPY --from=build /app/dist/ /usr/share/nginx/html/

EXPOSE 80
