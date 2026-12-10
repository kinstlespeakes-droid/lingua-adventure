# Lingua Adventure — 协作规范与基线说明 (`BRIDGE.md`)

## 1. 协作流程与工程约束
- 所有开发须严格遵守 [AGENTS.md](AGENTS.md)、[docs/schema_v1.md](docs/schema_v1.md) 与 [docs/api.md](docs/api.md)。
- 严禁提交 `.env` 及任何真实 API Key（阿里云 OSS、讯飞 ISE、LLM / 云端 TTS Key）；敏感配置统一使用环境变量注入并保留 `.env.example`。
- 每次提交前必须本地通过：
  - Go 后端：`cd server && go vet ./... && go test ./...`
  - Flutter 客户端：`cd app && flutter analyze && flutter test`

## 2. Sprint 2 已验收基线（不可回退）
- **首页星星数**：`20` 颗（初始 `15` + 首次完成作业 `+5`，重做不重复累加）
- **我的作业状态**：`已完成 3/3`（听音选图 + 按住跟读评分 + 拼写填空，含错题本）
- **课程进度基线**：`L1_02 (Milo's Morning)` 默认/恢复定位在 **第 2/5 单元**（含 `sun`、`morning`、`milk` 跟读互动与 2 分 15 秒视频）
- **双角色与独立声线**：
  - `Milo`（活力小狮子，男声 `1.0x`）与 `Luna`（温柔小猫老师，女声 `0.9x`）纯 `CustomPainter` 绘制
  - 对话历史按 `character_id` 独立存储在 Hive，切换角色与刷新互不串台
- **游戏与课程列表**：底部「游戏」Tab 挂载单词消消乐（180s + 3 连消 Combo）；`All Lessons` 为儿童版 12 节大卡片（L2 锁定）
