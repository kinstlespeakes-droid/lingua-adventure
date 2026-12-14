# Sprint 7 验收报告：课程内容填充（五单元差异化 + 样板课 + 标题切边修复）

**仓库**：`https://github.com/kinstlespeakes-droid/lingua-adventure`  
**起始基线**：`2208f570d192e61b6b4fa159257ec8e12e7b2c49` (Sprint 6)  
**日期**：2026-12-14  

---

## 一、核心问题修复说明

### 1. 标题切边与右侧布局空洞修复 (`P0-1`)
- **问题根因**：旧版播放器左侧叠加了无安全边距的文本浮层且视频容器使用 `BoxFit.cover` 裁剪，导致 `Milo's Morning / Good morning!` 等长标题被裁成 `lo's Morning`；右侧控制面板在倍速/字幕按钮下方存在大片空白。
- **修复方案**：
  - 在 `app/lib/features/lesson/lesson_unit_stages.dart` 新增 `AdaptiveLessonTitleBanner`，左右预留 `24dp` 安全边距，标题采用 `FittedBox(fit: BoxFit.scaleDown)` + 最多两行自适应缩字，禁止溢出裁剪。
  - 将遗留视频舞台 `_buildVideoStage` 的 `BoxFit.cover` 改为 `BoxFit.contain`，避免任何画面裁切。
  - 彻底重构右侧面板为 **单元专属教学面板 (`_RightUnitPanel`)**：随当前单元实时展示「本单元目标 + 歌词列表 / 故事台词点读列表 / 8词掌握状态列表 / 对话进度与句型提示卡 / 游戏得分+Combo+倒计时」以及底部「完成本单元，进入下一步」按钮；将「本单元得分、单词发音胶囊、0.75x/1x/1.25x 倍速、字幕开关」收拢至底部紧凑控制条，消灭右侧大片空白。

### 2. 样板课词表对齐说明 (`P0-3`)
- 按工单要求“以仓库 `l1_curriculum_data.dart` 为准，如不一致以仓库为准并在报告说明”：`L1_01 (Hello Milo)` 沿用仓库 `l1_curriculum_data.dart` 的 8 词配置：
  - **核心词 (4)**：`hello`, `sun`, `morning`, `milk`
  - **拓展词 (4)**：`bird`, `fish`, `wave`, `smile`
  - **核心句型 (2)**：`This is...` / `What is...?`

### 3. 五单元独立完成判定与北极星埋点 (`P0-6`)
- `LessonProgressData` 新增 `completedUnits` (`Set<int>`) 字段，独立追踪 `1..5` 单元完成状态；仅当 5 个单元全部完成（`allFiveUnitsCompleted`）时将课程 `status` 标记为 `completed`。
- 切换与完成单元时分别上报脱敏北极星埋点 `unit_start` 与 `unit_complete`（附带 `lesson_id`、`unit_type`、`duration_sec`）。
- 故事理解题、跟读及游戏错题按 `listening`（听辨）/ `reading`（认读）/ `pronunciation`（发音）分类记入本地错题本。

---

## 二、全册 12 课五单元内容清单 (`L1_01` – `L1_12`)

所有 12 课的 5 个单元（`Warm Up` / `Story` / `Words` / `Talk` / `Game`）均由 `app/lib/features/lesson/lesson_unit_content.dart` (`LessonUnitCatalog`) 独立配置，无任何共享占位模板：

| 课次 | 标题 | 1. Warm Up（主题儿歌） | 2. Story（4场景8句 + 理解题） | 3. Words（8词：4核心+4拓展） | 4. Talk（4轮引导对话） | 5. Game（专属小游戏轮换） |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **L1_01** | Hello Milo | 《Hello Song（你好歌）》 | Milo 第一天上学门口遇 Luna 并打招呼（听音选图理解题） | `hello, sun, morning, milk` + `bird, fish, wave, smile` | Milo 引导自我介绍与问候 `Hello, Milo!` / `My name is...` | `listenPick` 听音选图找朋友 |
| **L1_02** | Milo's Morning | 《Good Morning Song（早安歌）》 | Milo 起床、刷牙、喝牛奶、背书包上学（听音选图理解题） | `sun, morning, milk, brush` + `wake up, wash, breakfast, school` | 早晨问候与刷牙喝奶对话 `Good morning!` | `dragOrder` 晨间顺序拖拽 |
| **L1_03** | Farm Animals | 《Old MacDonald Farm（农场动物歌）》 | Milo 参观农场认识猪牛羊鸡（听音选图理解题） | `pig, cow, duck, sheep` + `farm, barn, grass, hen` | 用 `It is a...` / `I see...` 描述农场动物 | `wordMatch` 农场单词消消乐 |
| **L1_04** | Colors Around Us | 《Rainbow Colors（彩虹颜色歌）》 | Milo 找彩色气球与颜料画彩虹（听音选图理解题） | `red, blue, yellow, green` + `pink, orange, purple, rainbow` | 问答物品颜色 `It is red.` / `I see blue.` | `spotDiff` 找不同选色卡 |
| **L1_05** | Count with Milo | 《1-2-3-4 Jump（数字跳跃歌）》 | Milo 数苹果、小鸟与积木数量（听音选图理解题） | `one, two, three, four` + `five, six, count, star` | 用 `I have...` 回答数量提问 | `spellPuzzle` 数字拼图拼词 |
| **L1_06** | My Happy Family | 《Happy Family Song（快乐家庭歌）》 | Milo 介绍爸爸妈妈与妹妹回家吃饭（听音选图理解题） | `mom, dad, sister, brother` + `grandma, grandpa, baby, family` | 用 `This is my...` 介绍家人 | `petFeed` 喂宠物波比选词 |
| **L1_07** | Sweet Fruit Garden | 《Yummy Fruit Song（香甜水果歌）》 | Milo 与 Luna 逛果园摘水果做沙拉（听音选图理解题） | `apple, banana, pear, grape` + `peach, orange, sweet, juice` | 用 `I like...` / `I want...` 表达喜好 | `listenPick` 听音摘水果 |
| **L1_08** | My Little Classroom | 《In My Classroom（小小教室歌）》 | Milo 整理书包、铅笔与课桌准备上课（听音选图理解题） | `book, pen, desk, bag` + `chair, ruler, eraser, pencil` | 询问与展示文具 `I have a book.` | `dragOrder` 书包整理排序 |
| **L1_09** | Weather Fun | 《Weather Song（天气变变变）》 | Milo 观察晴天、雨天、刮风与多云选衣服（听音选图理解题） | `sunny, rainy, windy, cloudy` + `snowy, warm, cold, umbrella` | 用 `It is...` 描述当日天气 | `wordMatch` 天气消消乐 |
| **L1_10** | Toy Box | 《My Toy Box（玩具总动员）》 | Milo 打开玩具箱与朋友分享球、小车、风筝（听音选图理解题） | `ball, car, doll, kite` + `robot, teddy, train, blocks` | 用 `Let's play...` 邀请玩玩具 | `spotDiff` 玩具找不同 |
| **L1_11** | Move Your Body | 《Head Shoulders Knees（身体律动歌）》 | Milo 做早操点鼻子、拍拍手、跳一跳（听音选图理解题） | `eye, ear, nose, hand` + `head, mouth, leg, jump` | 用 `I can...` 演示身体动作 | `spellPuzzle` 身体部位拼词 |
| **L1_12** | Good Night Story | 《Twinkle Star（晚安摇篮曲）》 | Milo 睡前收拾房间、关灯盖被道晚安（听音选图理解题） | `bed, moon, star, sleep` + `lamp, pillow, dream, night` | 用 `Good night...` 互道晚安 | `petFeed` 睡前喂宠物选词 |

---

## 三、自动化测试与静态检查结果

1. **Flutter 静态分析**：
   - 命令：`cd lingua_adventure/app && flutter analyze --no-pub`
   - 结果：`No issues found! (ran in 3.8s)`（0 Error / 0 Warning）
2. **Flutter 自动化测试（55 项全绿，新增 12 项 Sprint 7 专项测试）**：
   - 命令：`cd lingua_adventure/app && flutter test --no-pub`
   - 结果：`00:25 +55: All tests passed!`（包含 `test/sprint7_test.dart` 12 项：全 12 课五单元内容完整性与差异化校验、样板课 `L1_01`/`L1_02` 词句覆盖、6种游戏轮换、年龄段音标显隐控制、长标题自适应无溢出、`completedUnits` 5单元独立完成判定及全绿回归）
3. **Go 后端检查与单测**：
   - 命令：`cd lingua_adventure/server && go vet ./... && go test ./...`
   - 结果：全部包通过（`cmd/api`, `internal/analytics`, `internal/auth`, `internal/common`, `internal/course`, `internal/dialogue`, `internal/pronunciation`, `internal/sync`, `internal/tts` 均为 `ok`）

---

## 四、实测截图归档 (`review/`)

- `review/sprint7-l101-unit1-warmup.png`：`L1_01` 单元 1（Warm Up 热身儿歌）
- `review/sprint7-l101-unit2-story.png`：`L1_01` 单元 2（Story 情景故事 + 台词点读）
- `review/sprint7-l101-unit3-words.png`：`L1_01` 单元 3（Words 8词大卡精讲）
- `review/sprint7-l101-unit4-talk.png`：`L1_01` 单元 4（Talk 4轮引导对话）
- `review/sprint7-l101-unit5-game.png`：`L1_01` 单元 5（Game 听音选图专属闯关）
- `review/sprint7-l102-story-title.png`：`L1_02` Story 页实测，`Milo's Morning` 标题完整无切边
