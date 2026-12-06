# Rainbond 生产部署

本项目使用 Node 构建 Vue 前端，使用官方 Nginx 镜像运行打包产物。最终镜像不运行 Node 或 Vite，也不需要单独安装 Nginx Proxy Manager。后端继续使用自己的 Java 容器。

```text
浏览器 HTTPS
  └─ Rainbond 网关（域名、证书）
       └─ 前端组件 HTTP:80（本仓库镜像）
            ├─ /                 → Vue 页面、静态文件
            └─ /prod-api/*        → 后端组件 HTTP:8080，去掉 /prod-api 前缀
```

## 1. 从代码仓库构建前端

1. 把 `Dockerfile`、`.dockerignore`、`deploy/`、`.env.production`、`.gitignore` 和 `package-lock.json` 一起提交到前端仓库。本项目原先忽略了锁文件，现已取消这条忽略规则；Docker 构建需要仓库中存在锁文件。
2. 在 Rainbond 中为前端创建代码构建组件，选择仓库根目录的 `Dockerfile`，构建上下文为仓库根目录。
3. 配置前端容器端口 `80`，协议 HTTP，对外访问通过 Rainbond 网关发布，不需要在宿主机手动占用 80 端口。
4. 配置前端到后端的依赖/内网通信，确认后端监听端口为 `8080`。
5. 按下面的连接方式设置前端运行环境变量，保存后重新部署/重启前端组件。
6. 配置前端域名和 HTTPS 证书，TLS 在 Rainbond 网关终止，容器内使用 HTTP 即可。

| 环境变量 | 默认值 | 含义 |
| --- | --- | --- |
| `BACKEND_HOST` | `127.0.0.1` | 前端容器实际可达的后端地址，只填写主机名或 IP，不带协议、端口和路径 |
| `BACKEND_PORT` | `8080` | 后端连接端口 |

默认值适用于 Rainbond 已配置前端依赖后端、且连接信息显示可通过本地代理 `127.0.0.1:8080` 访问的情况。没有该代理时，`127.0.0.1` 只表示前端容器自身，不能直接访问另一个容器。

如果平台连接信息给出其他内网主机/端口，将它们分别填入 `BACKEND_HOST` 和 `BACKEND_PORT`。组件显示名称不一定是可解析域名，请以实际连接信息为准。使用域名时 Nginx 会在启动时解析它；域名必须能在前端容器中解析，解析地址变化后需重启前端组件。

不要覆盖官方镜像的入口命令：启动脚本会把 `deploy/nginx/default.conf.template` 中的环境变量替换成实际地址，生成 `/etc/nginx/conf.d/default.conf`，然后运行 Nginx。`BACKEND_HOST`、`BACKEND_PORT` 是运行配置，修改后重启即可，不用重新构建前端。

`.env.production` 中的 `VITE_APP_BASE_API=/prod-api` 是构建配置，修改它需要重新构建。不能只在运行中的 Nginx 容器上设置 `VITE_APP_BASE_API` 来修改已打包的页面。`npm run preview` 不加载本部署的 Nginx 代理，完整生产验证请使用镜像。

## 2. 验证发布结果

- `https://你的域名/healthz` 返回 `ok`，可将其配置为前端 HTTP 健康检查路径；它只检查前端，不表示后端正常。
- 登录页面正常显示；直接刷新 `/login` 或其他前端子路由不会出现 Nginx 404。
- `/prod-api/captchaImage` 返回后端验证码 JSON，不能返回前端 HTML。
- 登录后头像、图片、上传和下载正常。Nginx 请求体限制为 `20m`；业务需要更大文件时，还需同步调整后端和网关限制。
- 首页 HTML 响应包含 `Cache-Control: no-store`；`/static/` 下的哈希资源长期缓存，缺失资源返回 404。

若接口返回 502，先检查后端是否运行、组件依赖、内网连接地址及端口；若接口返回 HTML，检查访问路径与代理配置。后端正常走同源代理时，浏览器无需跨域访问后端公网地址。

## 3. 三个前端如何隔离部署

推荐每个前端使用独立代码仓库（或同一仓库中的独立构建目录）、独立镜像、独立 Rainbond 组件、独立子域名，每个域名根路径都运行一个完整前端。

以下域名仅为示例，需要替换为自己持有并已解析到 Rainbond 网关的域名：

| 项目 | 前端组件 | 镜像示例 | 对外域名 | 容器端口 |
| --- | --- | --- | --- | --- |
| 管理后台 | `admin-web` | `registry.example.com/team/admin-web:20261206-1` | `admin.example.com` | 80 |
| 业务系统 | `business-web` | `registry.example.com/team/business-web:20261206-1` | `business.example.com` | 80 |
| 门户网站 | `portal-web` | `registry.example.com/team/portal-web:20261206-1` | `www.example.com` | 80 |

三个容器都监听 80 没有冲突：它们有独立的容器网络，外部访问由 Rainbond 网关按域名分发。每个前端各自配置 `BACKEND_HOST`、`BACKEND_PORT`；可以连接同一个后端，也可以连接各自的后端。

- 同一业务的三个前端：可放在同一个 Rainbond 应用中，分别作为三个组件，按需依赖共享后端。
- 三套独立业务：分别创建 Rainbond 应用，各自管理前端、后端、数据库和 Redis 依赖。
- 生产与测试：使用独立环境/团队及独立数据库等资源，分别设置权限和配置；不要把应用分组等同于严格的权限隔离。
- 每个项目使用独立发布版本，单独构建、升级和回滚。无需给前端挂载共享的静态文件目录。

独立子域名会分开浏览器的 localStorage；本项目的 Cookie 未指定父域，默认只属于当前主机。其他项目也应避免把登录 Cookie 的 Domain 设为共享父域，否则可能出现同名 Cookie 干扰。容器和域名隔离不代替后端权限校验；共享后端时，数据权限仍由后端控制。

不建议起步时将三个前端放到同一域名的 `/a/`、`/b/`、`/c/`：当前项目使用根路径 history 路由，子路径部署还需调整 Vite base、Router base、接口前缀，以及 Cookie 和浏览器存储命名空间。独立子域名可以直接使用当前配置。

## 4. 本地构建镜像（可选）

以下命令按照本地 Docker 默认架构构建，仅用于本地验证：

```bash
rtk docker build -t ruoyi-web:local .
rtk docker run --rm -p 18080:80 \
  -e BACKEND_HOST=host.docker.internal \
  -e BACKEND_PORT=8080 \
  ruoyi-web:local
```

Docker Desktop/OrbStack 的 `host.docker.internal` 可用于连接 Mac 宿主机上已启动的后端。访问 `http://localhost:18080`。

正式镜像优先让 Rainbond 构建。若在 Apple Silicon Mac 上构建后推送到 amd64 服务器，需要按节点架构构建；不要直接上传默认生成的 arm64 镜像。例如将仓库、版本替换为实际值后：

```bash
rtk docker buildx build --platform linux/amd64 \
  -t registry.example.com/team/ruoyi-web:20261206-1 --push .
```

若集群是 arm64，则使用 `linux/arm64`。官方 Node/Nginx 基础镜像支持常见 amd64、arm64 架构，仍需保证最终构建产物的架构与集群节点一致。
