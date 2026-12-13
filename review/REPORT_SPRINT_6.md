# Sprint 6 验收报告：专业评审全改（P0 上线前必做 + P1/P2 分期基础）

**基线提交**：`cb3bd19`（Sprint 5 3D 动画版）  
**状态**：P0 全部完成并验证，P1 基础已落盘，P2 与 P1 后续项已纳入排期

---

## 1. 核心改造清单与实测数据

### 1.1 产品与交互改版 (`app/lib/features/home/`, `core/config/`, `star_zone/my_paradise_page.dart`)
- **首页单任务聚焦**：首页仅保留「当前老师 3D 大形象（可点进对话）」「继续学习大按钮」「今日任务进度条」「星星余额徽章」「我的乐园入口」（含顶栏仅 5 个可点击元素，不含底部导航）。星星专区、单词收藏册、画画、宠物、城堡收拢至二级页 [my_paradise_page.dart](file:///C:/Users/MSN/我的云端硬盘/Antigravity_Bridge/lingua_adventure/app/lib/features/star_zone/my_paradise_page.dart)，学完一课或完成今日任务后高亮提示；底部导航保留 5 项：`首页 / 课程 / 对话 / 游戏 / 我的`。
- **年龄分层（6–8 岁 / 9–12 岁）**：首次打开弹出家长隐私授权与年龄段选择，[app_settings_service.dart](file:///C:/Users/MSN/我的云端硬盘/Antigravity_Bridge/lingua_adventure/app/lib/core/config/app_settings_service.dart) 持久化至本地 Hive 并通过 `PUT /api/v1/sync/profile` 同步云端；6–8 岁萌系采用 `≥ 64dp` 大按钮、暖阳配色与语音引导，9–12 岁酷系增加文字说明、个人历史对比榜与探索蓝配色；可在家长报告随时切换且不丢进度。
- **防误触与安全门禁**：家长入口移至「我的」页，需 **长按 3 秒 + 算术验证（`3 + 5 = ?`）** 才可进入；测试开关仅保留在家长报告内，开启后顶部常驻红色「测试模式已开启」提示条；花费星星解锁/兑换与一键删除儿童数据均需二次确认弹窗，核心操作内置 `500ms` 点击锁。
- **北极星指标埋点**：前端队列持久化 + `POST /api/v1/analytics/event` 上报，自动剥离 `raw_audio` / `phone` / `address` / `password` 等敏感字段。

### 1.2 教研与 AI 算法改版
- **L1 扩词至 96 词 + 24 句型**（[l1_curriculum_data.dart](file:///C:/Users/MSN/我的云端硬盘/Antigravity_Bridge/lingua_adventure/app/lib/features/lesson/l1_curriculum_data.dart) & [knowledge_base.json](file:///C:/Users/MSN/我的云端硬盘/Antigravity_Bridge/lingua_adventure/server/internal/dialogue/knowledge_base.json)）：L1_01–L1_12 每课 4 核心词 + 4 拓展词共 **96 词**、2 个递进句型，并标注剑桥 YLE Starters / 小学课标一级单元；宠物喂食词更新为已学词 `sun / milk / morning / brush`。
- **艾宾浩斯复习与错题分类**：[word_album_service.dart](file:///C:/Users/MSN/我的云端硬盘/Antigravity_Bridge/lingua_adventure/app/lib/features/album/word_album_service.dart) 支持 `1/3/7/14` 天复习间隔与 `新学 / 复习中 / 已掌握` 状态，每日任务固定包含复习任务（完成 +1 星）；错题本分类记录 `听辨错 / 认读错 / 发音错`。
- **发音评分标注**：儿童端明确显示「练习鼓励分」，家长端明确标注「当前为练习鼓励分，非专业发音测评，正式测评即将上线」。
- **通用音素口型映射与接口抽象**：[lipsync.dart](file:///C:/Users/MSN/我的云端硬盘/Antigravity_Bridge/lingua_adventure/app/lib/features/character/lipsync.dart) 实现 12 个基础音素口型（`/a/`, `/o/`, `/m/`, `/s/`, `/i/`, `/u/`, `/e/`, `/f/`, `/l/`, `/r/`, `/k/`, `/n/`）与通用拆词序列（覆盖 L1 96 词，延迟 ≤ 150ms）；后端 [pronunciation/service.go](file:///C:/Users/MSN/我的云端硬盘/Antigravity_Bridge/lingua_adventure/server/internal/pronunciation/service.go) 抽象 `PronunciationProvider`（`MockProvider` + `XunfeiISEProvider` 占位，`// TODO: 换真 Key`）并预留音素级字段。

### 1.3 后端安全、合规、云同步与监控
- **内容安全双审核**：[moderation.go](file:///C:/Users/MSN/我的云端硬盘/Antigravity_Bridge/lingua_adventure/server/internal/dialogue/moderation.go) 实现输入先审 + 输出再审（含拼音、谐音、拆字、英文变体、PII 拦截），预留阿里云/腾讯云内容安全接入点（`// TODO: 换真 Key`），并记录脱敏审计日志（`GET /api/v1/dialogue/logs`）。
- **对话分层与 6 角色卡**：[characters.json](file:///C:/Users/MSN/我的云端硬盘/Antigravity_Bridge/lingua_adventure/server/internal/dialogue/characters.json) 定义 6 位老师性格、口头禅与禁用词；知识库 120 条目按角色语气独立重写，课外 L1–L2 延伸走 `LLMProvider` 抽象（`MockLLMProvider` 限制 ≤ 2 句）。
- **隐私合规与云同步**：新增儿童隐私政策页 `/privacy`、家长授权拒绝即试用（禁用录音）、一键彻底删除儿童数据 `DELETE /api/v1/user/child-data`、云端档案与账本按 `dedup_key` 合并同步 `GET/PUT /api/v1/sync/profile`、AI 调用成本统计与慢接口（>500ms）告警中间件。

### 1.4 3D 标志配饰、场景动态与性能控制
- **2D & 3D 标志配饰一致性**：Milo 红围巾、Luna 紫蝴蝶结、Bruno 蓝领带、Ruby 粉发卡、Ollie 圆框眼镜、Mia 竹子发夹已在 2D `CustomPainter` 与 Blender 3D 模型中同步落地；`castle_scene.glb` `idle` 增加太阳微转与云朵/旗帜动态。
- **选老师弹窗按需加载**：仅当前选中老师加载 `Character3DView`，其余 5 位使用 2D `CharacterAvatar` 占位（单元测试与浏览器验证通过）。
- **浏览器实测性能**（[sprint6_metrics.json](file:///C:/Users/MSN/我的云端硬盘/Antigravity_Bridge/lingua_adventure/review/sprint6_metrics.json)）：`home_js_heap_mb = 43 MB`（远低于 `< 200 MB` 预算），`console_errors = []`（0 报错）。
- **设计系统文档**：已落盘 [docs/design-system.md](file:///C:/Users/MSN/我的云端硬盘/Antigravity_Bridge/lingua_adventure/docs/design-system.md)。

---

## 2. 自动化测试与设备矩阵验证

1. **Go 后端 (`lingua_adventure/server`)**：
   - `go vet ./... && go test ./...`：全部包通过（含新增 `analytics`、`sync` 单测与 `dialogue` 拼音/拆字/变体护栏单测）。
2. **Flutter 前端 (`lingua_adventure/app`)**：
   - `flutter analyze --no-pub`：`No issues found! (ran in 3.4s)`。
   - `flutter test --no-pub`：**`+43: All tests passed!`**（含新增 16 项 Sprint 6 专项测试，涵盖 96 词扩充、宠物喂食词、12 音素口型、艾宾浩斯复习、错题分类、年龄切换不丢进度、拒绝授权禁录音、500ms 点击锁、算术门禁、我的乐园、跨页面数据对账、选老师单 3D 占位、隐私页与设计文档检查）。
3. **5 端设备矩阵与 6 张核心验收截图 (`lingua_adventure/review/`)**：
   - 核心截图：`sprint6-home-focused.png`、`sprint6-age-select.png`、`sprint6-parent-gate.png`、`sprint6-parent-report.png`、`sprint6-album-review.png`、`sprint6-teacher-picker.png`。
   - 设备矩阵截图：`sprint6-matrix-desktop.png`（1280×800）、`sprint6-matrix-ipad.png`（1024×768）、`sprint6-matrix-iphone.png`（390×844）、`sprint6-matrix-wechat.png`（412×800）、`sprint6-matrix-android_tablet.png`（960×600 + Chrome DevTools 4x CPU 限流模拟）。

---

## 3. 后续排期（未在本 Sprint 落地）

- **P1（上线后 2 周）**：家长端独立小程序、作品分享、真实讯飞 ISE 语音评测接入（替换 `XunfeiISEProvider` 占位实现）。
- **P2（1 个月后）**：大模型自由对话真 Key 接入、3D 模型手工精修 V2、原生 App 上架、付费订阅体系。
