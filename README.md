# Lingua Adventure (Sprint 1)

横屏平板优先的少儿英语互动学习 MVP（Flutter 客户端 + Go 后端）。

## 目录结构

```text
lingua_adventure/
├── AGENTS.md                 # 全局工程规范与范围红线
├── README.md                 # 本地启动与环境变量说明
├── .github/workflows/ci.yml  # GitHub Actions (go vet + flutter analyze)
├── app/                      # Flutter 3.24+ / Dart 3.5+ 客户端（横屏平板优先）
├── server/                   # Go 1.22+ / Gin / Gorm 后端服务
├── ai-service/.gitkeep       # Sprint 3 AI 服务占位目录
└── docs/api.md               # Sprint 1 HTTP 接口契约文档
```

## 1. 数据库与缓存启动（PostgreSQL 15 + Redis 7）

```bash
cd server
docker compose up -d
```

可通过 `docker compose ps` 确认 `postgres` (`5432`) 与 `redis` (`6379`) 处于 `healthy` 状态。

## 2. 环境变量说明 (`server/.env`)

复制示例配置：

```bash
cd server
cp .env.example .env
```

核心变量说明：

| 变量名 | 说明 | 默认/示例值 |
| --- | --- | --- |
| `SERVER_PORT` | HTTP 监听端口 | `8080` |
| `POSTGRES_DSN` | PostgreSQL 15 连接串 | `host=localhost user=lingua password=lingua_dev_pass dbname=lingua_adventure port=5432 sslmode=disable TimeZone=Asia/Shanghai` |
| `REDIS_ADDR` | Redis 7 地址 | `localhost:6379` |
| `REDIS_PASSWORD` | Redis 密码（无则留空） | `` |
| `REDIS_DB` | Redis DB 索引 | `0` |
| `JWT_SECRET` | JWT HMAC-SHA256 签名密钥（**生产必改**） | — |
| `JWT_EXPIRE_HOURS` | JWT 有效期（小时，7 天 = 168） | `168` |
| `OSS_ENDPOINT` | 阿里云 OSS Endpoint（留空则自动降级） | — |
| `OSS_BUCKET` | 阿里云 OSS Bucket 名称 | — |
| `OSS_CDN_DOMAIN` | 阿里云 CDN 加速域名 | — |
| `OSS_ACCESS_KEY_ID` | 阿里云 AccessKey ID | — |
| `OSS_ACCESS_KEY_SECRET` | 阿里云 AccessKey Secret | — |
| `FALLBACK_HLS_URL` | 未配置 OSS 时的兜底测试 `.m3u8` 地址 | `https://test-streams.mux.dev/x36xhzz/x36xhzz.m3u8` |

## 3. 后端运行与检查

```bash
cd server
go mod tidy
go vet ./...
go test ./...
go run ./cmd/api
```

启动后将自动完成：
1. `AutoMigrate` 建表（`users`、`lessons`）。
2. 自动 Seed 2 条 L1 示例课程（`L1_01`、`L1_02`）。
3. 暴露 `GET /health`、`POST /api/v1/auth/login`、`GET /api/v1/courses/levels`、`GET /api/v1/lessons/:id`（详见 [docs/api.md](docs/api.md)）。

## 4. 客户端运行与检查

> 若首次在真机/模拟器运行且当前工程尚未生成原生平台壳目录，请先在 `app/` 下执行 `flutter create .` 补齐 `android/` / `ios/` 平台目录。

```bash
cd app
flutter pub get
flutter analyze
flutter test
flutter run --dart-define=API_BASE_URL=http://localhost:8080
```

Android 模拟器连接宿主机后端可使用 `--dart-define=API_BASE_URL=http://10.0.2.2:8080`。
