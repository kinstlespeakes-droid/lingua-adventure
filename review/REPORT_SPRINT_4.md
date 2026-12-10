# Sprint 4 试跑交付报告 (`REPORT_SPRINT_4`)

## 1. 任务完成情况（T0–T6）

- **T0 · 基线核验**：
  - 起始基线为 Sprint 3 最新提交 `d2a2fab`，后端 `:8080` 健康检查 `200 OK`。
  - 保留用户浏览器本地 Hive（`homework_state_v1`、`lesson_progress_v2`）已有数据不清空，确保原有星星、作业 `3/3` 与学习进度不丢失。

- **T1 · 单词收藏册 + 每日小任务 + 星星防刷接入**：
  - 新增 [word_album_service.dart](file:///C:/Users/MSN/我的云端硬盘/Antigravity_Bridge/lingua_adventure/app/lib/features/album/word_album_service.dart) 与 [word_album_page.dart](file:///C:/Users/MSN/我的云端硬盘/Antigravity_Bridge/lingua_adventure/app/lib/features/album/word_album_page.dart)（路由 `/album`）：按 `L1_01`–`L1_12` 分组展示 48 张单词卡，已学点亮彩色卡片、未学灰色轮廓、点击翻面显示中文并支持点读发音；集满一课通过星星账本奖励 `+1` 颗星，集满 12 课发放小皇冠徽章 `👑`。
  - 新增 [daily_quests_service.dart](file:///C:/Users/MSN/我的云端硬盘/Antigravity_Bridge/lingua_adventure/app/lib/features/quests/daily_quests_service.dart)：每日固定 3 个小任务（从 `跟读 3 个词`、`玩 1 局单词消消乐`、`和当前老师聊 1 句课内对话`、`复习收藏册里 3 张卡` 池中选取），3 个全完成通过账本发放 `+2` 颗星（每日仅一次），连续 7 天发徽章、断签仅重置连续天数不清零星星。
  - 消消乐（[word_match_game_page.dart](file:///C:/Users/MSN/我的云端硬盘/Antigravity_Bridge/lingua_adventure/app/lib/features/game/word_match_game_page.dart)）接入每日最多前 3 局给星防刷逻辑，第 4 局起只计分不给星。

- **T2 · 星星账本 + 星星专区首页**：
  - 新增 [star_ledger_service.dart](file:///C:/Users/MSN/我的云端硬盘/Antigravity_Bridge/lingua_adventure/app/lib/core/storage/star_ledger_service.dart)：记录每笔日期、来源/用途、变动数量与余额，支持防重复 `dedupKey` 与扣星校验；升级 [homework_storage_service.dart](file:///C:/Users/MSN/我的云端硬盘/Antigravity_Bridge/lingua_adventure/app/lib/core/storage/homework_storage_service.dart) 支持 `deductStars` 与首页余额同步。
  - 新增 [star_zone_page.dart](file:///C:/Users/MSN/我的云端硬盘/Antigravity_Bridge/lingua_adventure/app/lib/features/star_zone/star_zone_page.dart)（路由 `/star-zone`）：顶部固定展示当前余额与今日账本摘要，并提供新老师解锁、贴纸与皮肤货架、单词收藏册及三大玩法入口。
  - 升级家长入口 [parent_report_page.dart](file:///C:/Users/MSN/我的云端硬盘/Antigravity_Bridge/lingua_adventure/app/lib/features/parent/parent_report_page.dart)：新增星星账本明细（今日赚/花、来源与余额）、单词收藏册统计及家长默认老师设置（孩子仍可自由切换）。

- **T3 · 新增 4 位角色（Bruno、Ollie、Ruby、Mia）**：
  - 前端 [character_provider.dart](file:///C:/Users/MSN/我的云端硬盘/Antigravity_Bridge/lingua_adventure/app/lib/features/character/character_provider.dart) 与 [character_avatar.dart](file:///C:/Users/MSN/我的云端硬盘/Antigravity_Bridge/lingua_adventure/app/lib/features/character/character_avatar.dart) 扩充为 6 位 `CustomPainter` 老师（均支持 `happy`/`encourage`/`correct` 3 种表情）及 `🐾 全部6位` 切换器。
  - 后端 [dialogue/service.go](file:///C:/Users/MSN/我的云端硬盘/Antigravity_Bridge/lingua_adventure/server/internal/dialogue/service.go) 与 [knowledge_base.json](file:///C:/Users/MSN/我的云端硬盘/Antigravity_Bridge/lingua_adventure/server/internal/dialogue/knowledge_base.json) 扩充 6 位角色每词 2–3 条性格化回答，并将变体轮换修复为按 `character_id + word` 独立轮换，彻底消除连续问同一词重复回答问题。
  - 后端 [tts/service.go](file:///C:/Users/MSN/我的云端硬盘/Antigravity_Bridge/lingua_adventure/server/internal/tts/service.go) 锁定 6 位角色音色与语速，并在 `server/static/audio/{bruno,ollie,ruby,mia}/` 下生成共 36 个预录 `.wav` 音频文件（Luna 原有 9+40 音频保持不变）。

- **T4 & T6 · 贴纸/皮肤货架 + 三大玩法基础版**：
  - 新增 [star_zone_catalog.dart](file:///C:/Users/MSN/我的云端硬盘/Antigravity_Bridge/lingua_adventure/app/lib/features/star_zone/star_zone_catalog.dart)（4 款贴纸 `5–15` 星、2 款皮肤 `25–35` 星，已购进「我的物品」可反复使用）。
  - 新增 [drawing_page.dart](file:///C:/Users/MSN/我的云端硬盘/Antigravity_Bridge/lingua_adventure/app/lib/features/star_zone/drawing_page.dart)（`/drawing`）、[pet_page.dart](file:///C:/Users/MSN/我的云端硬盘/Antigravity_Bridge/lingua_adventure/app/lib/features/star_zone/pet_page.dart)（`/pet`）、[castle_page.dart](file:///C:/Users/MSN/我的云端硬盘/Antigravity_Bridge/lingua_adventure/app/lib/features/star_zone/castle_page.dart)（`/castle`），支持贴纸与单词卡联动，严禁刷星或上传。

- **T5 · 首页儿童化 UI 美化**：
  - 修改 [home_page.dart](file:///C:/Users/MSN/我的云端硬盘/Antigravity_Bridge/lingua_adventure/app/lib/features/home/home_page.dart)：浅蓝天空+白云+草地背景、顶部 Milo+Luna 双头像与问候语、Level 1 弯曲冒险地图+12 课旗帜、Level 2 亮蓝雪山+金色锁+「学完 Level 1 就能打开哦！」、右侧三张渐变插画卡及底部带表情加粗导航栏。

## 2. 自动化测试与截图验证

- **后端 (`go vet ./... && go test ./...`)**：全部通过（含新增 6 角色与按 `character + word` 防连续重复单测）。
- **前端 (`flutter analyze && flutter test`)**：`No issues found!`，`00:02 +15: All tests passed!`（15 项全绿，含 `StarZonePage` 扣星解锁 Bruno 与 `WordAlbumPage` 点亮翻面单测）。
- **实测截图（`lingua_adventure/review/`）**：
  - [sprint4-home.png](file:///C:/Users/MSN/我的云端硬盘/Antigravity_Bridge/lingua_adventure/review/sprint4-home.png)
  - [sprint4-star-zone.png](file:///C:/Users/MSN/我的云端硬盘/Antigravity_Bridge/lingua_adventure/review/sprint4-star-zone.png)
  - [sprint4-word-album.png](file:///C:/Users/MSN/我的云端硬盘/Antigravity_Bridge/lingua_adventure/review/sprint4-word-album.png)
