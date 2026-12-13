# Sprint 5 验收报告：3D 动画版（6 位老师 + 城堡/宠物场景）

**基线提交**：`aeb6871`（Sprint 4 返工提交）  
**状态**：已完成实现、构建验证、浏览器实测与自动化测试

---

## 1. 交付内容概览

1. **6 位老师 3D 模型与骨骼动画 (`app/assets/models/characters/*.glb`)**：
   - 使用 Blender 5.3.1 建模并绑定骨骼（`root`, `body`, `arm_L`, `arm_R`, `head`, `eye_L`, `eye_R`, `jaw`, `tongue`, `mouth`），使用单张 `1024x1024` 调色板纹理导出 `.glb`。
   - 内置 9 段动作：`idle`（3.0s 呼吸 + 眨眼 + 轻微点头）、`happy`（1.2s）、`encourage`（1.0s）、`correct`（1.0s）、`talk`（通用对话循环）及 4 个固定词口型动画（`talk_sun`, `talk_morning`, `talk_milk`, `talk_brush`）。
2. **WAV 驱动口型同步与 3D 视图封装 (`app/lib/features/character/`)**：
   - `lipsync.dart` 硬编码 `sun` / `morning` / `milk` / `brush` 词库口型映射与起音偏移，`reply_*.wav` 使用通用 `talk` 循环，不依赖 Web Speech 猜性别。
   - `character_3d_view.dart` + `web/la3d.js` 接入 `model_viewer_plus`（`1.10.0`），加载期间展示转圈与老师名称（不白屏），保留 `CharacterAvatar` 2D `CustomPainter` 作为降级兜底（`FPS < 20` 或加载超时自动切回 2D 并输出 `[3D] fallback to 2D` 日志）。
   - 首页仅渲染 1 个 3D 老师（当前选中老师），其余页面按需加载。
3. **城堡与宠物 3D 场景 (`app/assets/models/scenes/*.glb` & `app/lib/features/star_zone/`)**：
   - `castle_scene.glb`：支持点按城墙（`drop_wall`）、塔楼（`drop_tower`）、大门（`door_open`）、太阳（`sun_spin`）触发 3D 动画；保留积木解锁规则与贴纸 0.5s 缩放动画。
   - `poppy.glb`：支持读词喂食（`feed` 跳跃摇尾）、100% 开心度转圈（`spin`）+ 播音、点按波比抬头眨眼（`look`）；保留喂食词库与示例贴纸预览。
   - 画画页保持 2D 描红画布不变。

---

## 2. 模型资产规格与实测加载/口型数据

### 2.1 模型文件大小与面数

| 模型文件 | 三角面数 | 文件大小 (Bytes) | 文件大小 (KB / MB) | 纹理规格 |
| :--- | :---: | :---: | :---: | :---: |
| `milo.glb` | 9,552 | 385,640 | 376.6 KB (0.37 MB) | 单张 1024x1024 JPEG |
| `luna.glb` | 8,112 | 339,012 | 331.1 KB (0.32 MB) | 单张 1024x1024 JPEG |
| `bruno.glb` | 8,060 | 336,360 | 328.5 KB (0.32 MB) | 单张 1024x1024 JPEG |
| `ruby.glb` | 8,060 | 336,280 | 328.4 KB (0.32 MB) | 单张 1024x1024 JPEG |
| `ollie.glb` | 8,420 | 347,348 | 339.2 KB (0.33 MB) | 单张 1024x1024 JPEG |
| `mia.glb` | 9,000 | 366,136 | 357.6 KB (0.35 MB) | 单张 1024x1024 JPEG |
| **6 位老师合计** | **51,204** | **2,110,776** | **2.01 MB**（预算 ≤ 18 MB） | — |
| `castle_scene.glb` | 6,380 | 216,860 | 211.8 KB (0.21 MB) | 单张 1024x1024 JPEG |
| `poppy.glb` | 8,248 | 333,400 | 325.6 KB (0.32 MB) | 单张 1024x1024 JPEG |

### 2.2 实测加载时间、内存与口型延迟（`review/sprint5_3d_metrics.json`）

测试环境：Flutter Web Release 构建 + Playwright Chromium（`ANGLE (NVIDIA GeForce RTX 4060 Direct3D11)`），后端 `:8080` 内存模式。

- **首页首屏 3D 老师加载**：登录点击至 `la-teacher-milo-0` 加载完成 **`1.99s`**（≤ 4s 红线）；首页仅存在 1 个 `<model-viewer>`；`fps = 60`；`js_heap_mb = 34 MB`。
- **选老师弹窗 6 位老师加载**：**`0.97s`**，`js_heap_mb = 45 MB`。
- **对话页加载与切换**：初始老师 `0.12s`，切换至 `Luna` **`0.12s`**（≤ 1s 红线）。
- **场景加载与内存**：城堡页 **`0.28s`**，宠物页 **`0.23s`**（`js_heap_mb = 51 MB`，远低于 300 MB 红线）。
- **口型同步延迟实测（均 ≤ 150 ms）**：
  - `bruno`（`talk_sun` / `sun.wav`）：总延迟 **`91 ms`**（计划起音偏移 `50 ms` + 非计划延迟 `41 ms`）
  - `ruby`（`talk_morning` / `morning.wav`）：总延迟 **`16 ms`**（`0 ms` + `16 ms`）
  - `ollie`（`talk_milk` / `milk.wav`）：总延迟 **`16 ms`**（`0 ms` + `16 ms`）
  - `mia`（`talk_brush` / `brush.wav`）：总延迟 **`49 ms`**（`20 ms` + `29 ms`）
  - `audio_errors: []`，`console_errors: []`。

### 2.3 低端设备模拟与 2D 降级测试

> 说明：本次未使用物理 2GB 内存低端平板真机测试，低端场景通过 Chrome DevTools 性能限流与强制低帧率参数进行模拟验证。

1. **4x CPU 限流冷加载模拟 (`lowend_cpu4x`)**：
   - 在 `Emulation.setCPUThrottlingRate(4)` 冷缓存条件下，首页等待 `la-teacher-milo-0` 超过超时阈值（`24.18s`），触发自动降级保护（`load timeout la-teacher-milo-0`），页面切换至 2D `CustomPainter` 正常显示（`js_heap_mb = 32 MB`，`fps = 60`，无崩溃）。
2. **强制低帧率降级 (`?fakefps=12`)**：
   - 检测到 `fps=12 < 20` 后立即触发 `[3D] fallback to 2D: fps=12 < 20`，`teacher_viewers_still_in_dom = 0`（3D 节点完全卸载，平滑切回 2D 头像）。
3. **永久降级清单**：正常桌面/浏览器环境下 **无** 永久降级回 2D 的页面；所有页面仅在运行时检测到低帧率或加载超时时自动切换 2D 兜底。

---

## 3. 自动化测试与静态检查结果

1. **后端 (`lingua_adventure/server`)**：
   - `go vet ./...`：exit 0。
   - `go test ./...`：exit 0，所有测试包通过（`cmd/api`, `internal/auth`, `internal/common`, `internal/course`, `internal/dialogue`, `internal/pronunciation`, `internal/tts`；`cmd/lesson-validator` 无测试文件）。
2. **前端 (`lingua_adventure/app`)**：
   - `flutter analyze --no-pub`：`No issues found! (ran in 3.3s)`。
   - `flutter test --no-pub`：`+27: All tests passed!`（包含 `test/sprint5_3d_test.dart` 11 项 3D 模型/口型/加载/降级测试与 `test/widget_test.dart` 16 项回归测试）。

---

## 4. 验收截图清单 (`lingua_adventure/review/`)

- `sprint5-3d-milo.png`：首页 Milo 3D 展示（基线数据与布局完整保留）
- `sprint5-3d-teachers.png`：选老师弹窗 6 位老师 3D 展示与试听按钮
- `sprint5-3d-castle.png`：我的阳光小城堡 3D 场景
- `sprint5-3d-pet.png`：英语小宠物波比 3D 场景
