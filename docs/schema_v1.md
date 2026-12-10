# Lingua Adventure — Schema V1 契约规范 (`docs/schema_v1.md`)

> 本文档锁死 Sprint 2 起使用的课程配置 (`LessonSchemaV1`) 与自适应作业 (`HomeworkSchemaV1`) JSON 契约。所有字段严格使用 `snake_case`。

---

## 一、课程配置契约 (`LessonSchemaV1`)

### 1.1 顶层结构

| 字段 | 类型 | 必填 | 说明 |
| --- | --- | --- | --- |
| `schema_version` | string | 是 | 固定 `"1.0"` |
| `id` | string | 是 | 课程唯一 ID，如 `"L1_01"` |
| `level` | string | 是 | 级别枚举：`"L1"` \| `"L2"` |
| `title` | string | 是 | 课程标题 |
| `lesson_type` | string | 是 | `"standard_25m"`（标准课，须含 5 个连续 `step_index`）\| `"micro_10m"`（微课，支持任意 Step 拼装） |
| `duration` | int | 是 | 课程总时长（秒），标准课通常 `1500` |
| `character_default` | string | 是 | 默认伴学角色：`"milo"` \| `"luna"` |
| `bgm` | object | 是 | 背景音乐配置（`url`, `normal_volume`, `ducking_volume`） |
| `vocab_list` | array | 是 | 本课核心词汇表（`vocab_id`, `word`, `phonetic`, `meaning_zh`, `image_url`, `audio_url`） |
| `grammar_points` | array | 是 | 本课核心句型/语法点（`grammar_id`, `pattern`, `example`） |
| `steps` | array | 是 | 课程单元列表，按 `step_index` 从 `1` 连续递增 |

### 1.2 Step 类型枚举与字段

`type` 枚举值：
- `warmup_video` — 热身导入视频
- `story_video_overlay` — 故事主视频 + 互动 Overlay
- `vocab_drill` — 核心词汇操练（可配视频或卡片）
- `ai_dialogue_slot` — AI 情景对话插槽（Sprint 3 接入）
- `wrap_up_game` — 复习通关小游戏（Sprint 5 接入）

视频类 Step 字段：

| 字段 | 类型 | 必填 | 说明 |
| --- | --- | --- | --- |
| `step_index` | int | 是 | 从 1 开始连续递增 |
| `step_id` | string | 是 | 单元唯一标识，如 `"L1_01_S2"` |
| `type` | string | 是 | 见 Step 类型枚举 |
| `title` | string | 是 | 单元标题 |
| `duration` | int | 是 | 单元时长（秒），须 `> 0` |
| `resource_url` | string | 视频类必填 | `.m3u8` / 视频资源地址 |
| `subtitle_vtt` | string | 否 | 支持内联 WebVTT 文本（`WEBVTT...`）或 `.vtt` URL |
| `allow_speed` | float[] | 否 | 允许倍速列表，默认 `[0.75, 1.0]` |
| `interactions` | array | 否 | 视频内嵌 Overlay 互动点列表 |

### 1.3 Overlay 互动点 (`interactions`)

公共字段：
- `interaction_id` (string, 必填): 互动点唯一 ID
- `trigger_at_sec` (int, 必填): 触发秒数，必须满足 `0 < trigger_at_sec < step.duration`
- `pause_video` (bool, 必填): 触发时是否暂停视频
- `overlay_type` (string, 必填): `"quiz_choice"` \| `"follow_read"`
- `stay_timeout_sec` (int, 必填): 超时提示秒数
- `knowledge_id` (string, 必填): 关联知识点 ID，**必须存在于本课 `vocab_list[].vocab_id` 或 `grammar_points[].grammar_id`**

1. **`quiz_choice` 载荷**：
   - `question_text` (string)
   - `prompt_audio_url` (string, 可选)
   - `options` (array, 至少 2 项且恰好 1 项 `is_correct == true`)：
     - `id` (string), `label` (string), `image_url` (string, 可选), `is_correct` (bool)

2. **`follow_read` 载荷**：
   - `target_text` (string, 必填)
   - `record_camera` (bool)
   - `pass_score` (int, 默认 `60`)
   - `star_score` (int, 默认 `85`)
   - `max_asr_fail_before_fallback` (int, 默认 `2`)
   - `fallback_choice` (object, 必填): 结构同 `quiz_choice`（至少 2 项且恰好 1 项 `is_correct == true`），连续 `max_asr_fail_before_fallback` 次未过时自动降级展示该选择题，防止卡住孩子。

### 1.4 标准课示例片段

```json
{
  "schema_version": "1.0",
  "id": "L1_01",
  "level": "L1",
  "title": "Hello Milo",
  "lesson_type": "standard_25m",
  "duration": 1500,
  "character_default": "milo",
  "bgm": {
    "url": "https://cdn.example.com/bgm/sunny_loop.mp3",
    "normal_volume": 0.3,
    "ducking_volume": 0.08
  },
  "vocab_list": [
    {
      "vocab_id": "V_HELLO",
      "word": "hello",
      "phonetic": "/həˈləʊ/",
      "meaning_zh": "你好",
      "image_url": "",
      "audio_url": ""
    }
  ],
  "grammar_points": [
    {
      "grammar_id": "G_GREET_01",
      "pattern": "Hello, I am ...",
      "example": "Hello, I am Milo!"
    }
  ],
  "steps": [
    {
      "step_index": 1,
      "step_id": "L1_01_S1",
      "type": "warmup_video",
      "title": "Warm Up",
      "duration": 300,
      "resource_url": "https://test-streams.mux.dev/x36xhzz/x36xhzz.m3u8",
      "subtitle_vtt": "WEBVTT\n\n00:00:00.000 --> 00:00:05.000\nHello! Welcome to Lingua Adventure.",
      "allow_speed": [0.75, 1.0],
      "interactions": []
    }
  ]
}
```

---

## 二、自适应作业契约 (`HomeworkSchemaV1`)

供教研录题与 Sprint 4 自适应作业引擎直接对接。

### 2.1 顶层结构与 `adaptive_rule`

```json
{
  "schema_version": "1.0",
  "homework_id": "HW_L1_01",
  "lesson_id": "L1_01",
  "adaptive_rule": {
    "initial_difficulty": 1,
    "min_difficulty": 1,
    "max_difficulty": 3,
    "streak_to_level_up": 2,
    "downgrade_on_wrong": 1,
    "recommend_same_knowledge_on_wrong": true
  },
  "items": []
}
```

规则说明：
- 初始难度为 `1`，有效范围 `[1, 3]`。
- 连续答对 `2` 题难度 `+1`（上限 `3`）。
- 答错 `1` 题难度 `-1`（下限 `1`），并优先推送同一 `knowledge_id` 的巩固题。

### 2.2 6 种标准题型契约

所有题目共享基础字段：`item_id`, `type`, `difficulty` (1-3), `knowledge_id`, `prompt_text`, `prompt_audio_url`。

1. **`listen_pick_image`**（听音选图）
   ```json
   {
     "item_id": "Q1",
     "type": "listen_pick_image",
     "difficulty": 1,
     "knowledge_id": "V_HELLO",
     "prompt_text": "Listen and tap the matching picture.",
     "prompt_audio_url": "https://cdn.example.com/audio/hello.mp3",
     "options": [
       { "id": "A", "label": "Wave Hello", "image_url": "https://cdn.example.com/img/wave.png", "is_correct": true },
       { "id": "B", "label": "Sleep", "image_url": "https://cdn.example.com/img/sleep.png", "is_correct": false }
     ]
   }
   ```

2. **`follow_read`**（跟读评测）
   ```json
   {
     "item_id": "Q2",
     "type": "follow_read",
     "difficulty": 1,
     "knowledge_id": "G_GREET_01",
     "prompt_text": "Read aloud after Milo.",
     "prompt_audio_url": "https://cdn.example.com/audio/hello_milo.mp3",
     "target_text": "Hello, I am Milo!",
     "pass_score": 60,
     "star_score": 85
   }
   ```

3. **`spelling_blocks`**（字母块拼词）
   ```json
   {
     "item_id": "Q3",
     "type": "spelling_blocks",
     "difficulty": 2,
     "knowledge_id": "V_HELLO",
     "prompt_text": "Build the word you hear.",
     "prompt_audio_url": "https://cdn.example.com/audio/hello.mp3",
     "target_word": "hello",
     "letter_tiles": ["h", "e", "l", "l", "o", "a"]
   }
   ```

4. **`fill_in_blank`**（句型填空）
   ```json
   {
     "item_id": "Q4",
     "type": "fill_in_blank",
     "difficulty": 2,
     "knowledge_id": "G_GREET_01",
     "prompt_text": "Choose the right word to complete the sentence.",
     "prompt_audio_url": "",
     "sentence_template": "_____, I am Milo!",
     "options": [
       { "id": "A", "label": "Hello", "is_correct": true },
       { "id": "B", "label": "Apple", "is_correct": false }
     ]
   }
   ```

5. **`scene_dubbing`**（情景配音）
   ```json
   {
     "item_id": "Q5",
     "type": "scene_dubbing",
     "difficulty": 3,
     "knowledge_id": "G_GREET_01",
     "prompt_text": "Dub Milo's line in the video clip.",
     "prompt_audio_url": "",
     "clip_url": "https://cdn.example.com/clips/L1_01_dub.m3u8",
     "role_name": "milo",
     "target_text": "Hello, I am Milo!",
     "pass_score": 60
   }
   ```

6. **`mini_speech`**（自由小演讲）
   ```json
   {
     "item_id": "Q6",
     "type": "mini_speech",
     "difficulty": 3,
     "knowledge_id": "G_GREET_01",
     "prompt_text": "Introduce yourself in 1-2 sentences.",
     "prompt_audio_url": "",
     "reference_keywords": ["hello", "i am"],
     "min_duration_sec": 3,
     "max_duration_sec": 15
   }
   ```
