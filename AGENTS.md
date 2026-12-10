# Lingua Adventure — 全局工程规范 (AGENTS.md)

本文件为 `lingua_adventure` 项目的最高工程约束，所有本地及云端代理、开发者必须严格遵守。

## 1. 技术栈锁死

- **客户端 (`app/`)**:
  - Flutter `3.24+`, Dart `3.5+`
  - 状态管理与路由：`flutter_riverpod`、`go_router`
  - 本地存储：`hive`、`hive_flutter`、`flutter_secure_storage`
  - 视频与网络：`video_player`、`chewie`、`dio`
  - 交互形态：**横屏平板优先（Landscape Tablet First）**
- **后端 (`server/`)**:
  - Go `1.22+`
  - Web 框架与 ORM：`Gin`、`Gorm`
  - 数据存储：`PostgreSQL 15`、`Redis 7`
  - 鉴权：`JWT`（有效期 **7 天**，签发后同步写入 Redis）
- **AI 服务 (`ai-service/`)**:
  - Sprint 1 仅保留 `.gitkeep` 占位，Sprint 3 再启用。
- **CI (`/.github/workflows/ci.yml`)**:
  - GitHub Actions 自动执行 `flutter analyze` 与 `go vet ./...`。

## 2. 范围红线

1. **视觉规范（已授权升级）**：客户端采用**面向 6–12 岁儿童的平板横屏高饱和度卡通正式 UI**（大圆角 `20px–28px`、明亮暖色底与糖果色卡片、正文字号 `>= 18px`、内置 `CustomPainter` 矢量插画，严禁外链裂图）。
2. **功能隔离**：Sprint 1 严禁接入 Live2D、AI 对话、课后作业及消消乐等游戏模块。
3. **接口契约**：前后端 JSON 字段全部严格使用 `snake_case`，禁止擅自增删或自创字段。
4. **配置安全与 OSS 兜底**：
   - 严禁在代码中硬编码任何密钥、密码或 OSS 凭证，所有敏感配置统一从 `.env` 读取。
   - 未配置真实阿里云 OSS 凭证时，默认降级返回公开可用测试 HLS (`.m3u8`) 流地址（`https://test-streams.mux.dev/x36xhzz/x36xhzz.m3u8`），保证端到端播放闭环可测。
5. **未知细节处理**：遇未明确细节采用最简可运行方案，并标注 `// TODO(sprint2): ...`，严禁停下阻塞。
