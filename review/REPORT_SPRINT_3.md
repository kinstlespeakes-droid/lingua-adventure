# Sprint 3 交付与验收报告 (`REPORT_SPRINT_3`)

## 1. 任务完成情况

- **T0（Sprint 2 待补档截图）**：
  - [sprint2-makeup-guardrail.png](file:///C:/Users/MSN/我的云端硬盘/Antigravity_Bridge/lingua_adventure/review/sprint2-makeup-guardrail.png)：在自由对话页询问课外问题 `"你最喜欢玩什么游戏？"`，角色正确触发防跑题护栏并拉回当前课核心词（`"That's outside our class! 我们先学 sun 吧，试着问我 What is sun?"`）。
  - [sprint2-makeup-game-settlement.png](file:///C:/Users/MSN/我的云端硬盘/Antigravity_Bridge/lingua_adventure/review/sprint2-makeup-game-settlement.png)：从底部「游戏」Tab 完整打完一局单词消消乐，截图清晰展示通关结算面板、本局得分（`280 分`）及发放星星奖励（`⭐ 3 颗星星`）。

- **T1（补齐 `L1_03`–`L1_12` 真实内容，保留原有课名）**：
  - 修改 [repository.go](file:///C:/Users/MSN/我的云端硬盘/Antigravity_Bridge/lingua_adventure/server/internal/course/repository.go)，严格沿用原有课程标题（`L1_03 Farm Animals`、`L1_04 Colors Around Us`、`L1_05 Count With Milo`、`L1_06 Happy Family`、`L1_07 Yummy Fruits`、`L1_08 My Classroom`、`L1_09 Weather Fun`、`L1_10 Play With Toys`、`L1_11 Body & Move`、`L1_12 Bedtime Story`）。
  - 每节课均具备完整 5 单元结构（`1. 热身歌曲`、`2. 单词学习`、`3. 句型跟读`、`4. 情景对话`、`5. 游戏复习`），配置 4 个核心词、1 个核心句型、`[0.75, 1.0, 1.25]` 倍速、内联 WebVTT 字幕及 `quiz_choice` / `follow_read` 互动点（带 2 次失败降级兜底）。
  - 所有 40 个新词的本地女声（`zh-CN-XiaoxiaoNeural`, `0.9x`, `server/static/audio/luna/*.wav`）与男声（`Microsoft David Desktop`, `1.0x`, `server/static/audio/milo/*.wav`）音频均已生成并挂载在 [tts/service.go](file:///C:/Users/MSN/我的云端硬盘/Antigravity_Bridge/lingua_adventure/server/internal/tts/service.go) 与 [word_speaker_web.dart](file:///C:/Users/MSN/我的云端硬盘/Antigravity_Bridge/lingua_adventure/app/lib/features/lesson/word_speaker_web.dart)。

- **T2（自由对话知识库扩至 L1 全量 + 护栏修复）**：
  - 扩充 [knowledge_base.json](file:///C:/Users/MSN/我的云端硬盘/Antigravity_Bridge/lingua_adventure/server/internal/dialogue/knowledge_base.json)，覆盖全部 `L1_01`–`L1_12` 共 12 节课的核心词与核心句型，每条均含 Milo（`"Roar!..."`）与 Luna（`"Meow~..."`）各 2–3 条轮换变体。
  - 修复 [dialogue/service.go](file:///C:/Users/MSN/我的云端硬盘/Antigravity_Bridge/lingua_adventure/server/internal/dialogue/service.go) 中 `"你最喜欢玩什么游戏？"` 误匹配宽松提示词的问题，确保课外问题准确拉回当前 `lesson_id` 对应的核心词（如 `L1_02` 拉回 `sun`、`L1_07` 拉回 `apple`）。

- **T3（每节新课配作业 + 消消乐词库按课切换）**：
  - 新增共享课表数据 [l1_curriculum_data.dart](file:///C:/Users/MSN/我的云端硬盘/Antigravity_Bridge/lingua_adventure/app/lib/features/lesson/l1_curriculum_data.dart)。
  - 升级 [homework_page.dart](file:///C:/Users/MSN/我的云端硬盘/Antigravity_Bridge/lingua_adventure/app/lib/features/homework/homework_page.dart) 与 [homework_storage_service.dart](file:///C:/Users/MSN/我的云端硬盘/Antigravity_Bridge/lingua_adventure/app/lib/core/storage/homework_storage_service.dart)，支持 `L1_01`–`L1_12` 任一课程的 3 题作业，选项不含英文目标词且保留错题本/防重复加星逻辑。
  - 升级 [word_match_game_page.dart](file:///C:/Users/MSN/我的云端硬盘/Antigravity_Bridge/lingua_adventure/app/lib/features/game/word_match_game_page.dart)，支持按课切换词库，卡片与听音按钮均不显示英文目标词，维持 180 秒倒计时、3 连消与 `Combo` 奖励机制。

- **T4（课堂录像回放本地版）**：
  - 新增 [replay_storage_service.dart](file:///C:/Users/MSN/我的云端硬盘/Antigravity_Bridge/lingua_adventure/app/lib/features/lesson/replay_storage_service.dart) 与 [replay_page.dart](file:///C:/Users/MSN/我的云端硬盘/Antigravity_Bridge/lingua_adventure/app/lib/features/replay/replay_page.dart)，并在 [interaction_overlay.dart](file:///C:/Users/MSN/我的云端硬盘/Antigravity_Bridge/lingua_adventure/app/lib/features/lesson/interaction_overlay.dart) / [lesson_player_page.dart](file:///C:/Users/MSN/我的云端硬盘/Antigravity_Bridge/lingua_adventure/app/lib/features/lesson/lesson_player_page.dart) 中于跟读评分后自动保存本地回放记录。
  - 在首页「我的」Tab 增加「🎙️ 我的跟读回放」入口（路由 `/replays`），支持按课查看、本地播放与单条删除；全程无任何上传、分享或云端链接按钮，无权限/存储异常时不阻塞跟读。

- **T5（家长报告基础版）**：
  - 新增 [parent_report_page.dart](file:///C:/Users/MSN/我的云端硬盘/Antigravity_Bridge/lingua_adventure/app/lib/features/parent/parent_report_page.dart)，挂载于现有家长算术验证弹窗内的「📊 查看学习报告」入口（路由 `/parent-report`）。
  - 严格汇总真实本地数据：L1 整体进度（`X / 12 节`）、已开启课数、累计时长、当前星星总数（与首页一致）、已完成作业课数、最近作业得分与错题数；仅当存在跟读记录时才展示跟读次数与最近得分并标注 `Mock 演示分`，无记录时不编造任何平均分；无支付、订阅或排行榜。

## 2. 自动化测试结果

### 后端 (`go vet ./... && go test ./...`)
```
ok  	lingua_adventure/server/cmd/api	(cached)
?   	lingua_adventure/server/cmd/lesson-validator	[no test files]
ok  	lingua_adventure/server/internal/auth	(cached)
ok  	lingua_adventure/server/internal/common	(cached)
ok  	lingua_adventure/server/internal/course	0.033s
ok  	lingua_adventure/server/internal/dialogue	0.028s
ok  	lingua_adventure/server/internal/pronunciation	(cached)
ok  	lingua_adventure/server/internal/tts	(cached)
```

### 前端 (`flutter analyze && flutter test`)
- `flutter analyze`：`No issues found!`（0 Warning / 0 Error）
- `flutter test`：`00:02 +13: All tests passed!`（13 项全部通过，含新增 `ReplayListPage` 删除与无上传/分享校验、`ParentReportPage` 星星一致性与空跟读隐藏校验）

## 3. 基线与实时接口核验

- **后端实时接口**（`http://localhost:8080`）：
  - `GET /api/v1/courses/levels`：`L1 count: 12`, `L2 count: 0`
  - `GET /api/v1/lessons/L1_03` / `L1_07` / `L1_12`：均返回 5 个单元、4 个核心词
  - `POST /api/v1/dialogue/chat`（`L1_02`, `luna`, `"你最喜欢玩什么游戏？"`）：返回 `"That's outside our class! 我们先学 sun 吧，试着问我 What is sun?"`
  - `POST /api/v1/tts/speak`（`text: "apple"`）：Luna 返回 `zh-CN-XiaoxiaoNeural`（`female`, `rate: 0.9`），Milo 返回 `en-US-GuyNeural`（`male`, `rate: 1`）
- **前端预览基线**（`http://127.0.0.1:8090`）：
  - 首页初始星星保持 `20` 颗、作业卡片显示 `已完成 3/3`、`L1_02` 进度保持 `第 2/5 单元`、`L2` 保持灰色锁定「即将上线」、发音评分仍标注为 Mock、401 静默续签仅在 `kDebugMode` 下生效。
