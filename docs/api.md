# Lingua Adventure — Sprint 2 API 文档 (`docs/api.md`)

> 所有请求与响应 JSON 字段均严格采用 `snake_case`。完整课程 Schema 见 [schema_v1.md](schema_v1.md)。

## 通用说明

- **Base URL**: `http://localhost:8080`
- **CORS**: 服务端通过环境变量 `CORS_ALLOW_ORIGINS`（默认 `*`）放行 `Authorization` 与 `Content-Type` 头。
- **鉴权方式**: 受保护接口需携带 HTTP 请求头：
  ```http
  Authorization: Bearer <jwt_token>
  ```

---

## 1. 健康检查 `GET /health`

- **响应 `200 OK`**: `{"status":"ok"}`

---

## 2. 手机号 + 验证码登录 `POST /api/v1/auth/login`

- **请求体**: `{"phone":"13800138000","code":"123456"}`
- **响应 `200 OK`**:
  ```json
  {
    "token": "<jwt_token>",
    "expires_at": 1734451200,
    "user": {
      "id": 1,
      "phone": "13800138000",
      "nickname": "Explorer_8000",
      "created_at": "2026-12-10T12:00:00Z"
    }
  }
  ```

---

## 3. 获取课程级别列表 `GET /api/v1/courses/levels`

需携带 Bearer JWT。返回 L1–L2 级别与课程摘要：

```json
{
  "levels": [
    {
      "level": "L1",
      "title": "Level 1 - Starter",
      "lessons": [
        {
          "id": "L1_01",
          "level": "L1",
          "title": "Hello Milo",
          "lesson_type": "standard_25m",
          "duration": 1500
        },
        {
          "id": "L1_02",
          "level": "L1",
          "title": "Milo's Morning",
          "lesson_type": "micro_10m",
          "duration": 600
        }
      ]
    },
    {
      "level": "L2",
      "title": "Level 2 - Explorer",
      "lessons": []
    }
  ]
}
```

---

## 4. 获取课程 Schema V1 详情与学习进度 `GET /api/v1/lessons/{id}`

需携带 Bearer JWT。返回完整 `LessonSchemaV1` 配置及当前用户 `progress`（未学过默认 `current_step: 1, play_seconds: 0`）。

- **响应 `200 OK`**:
  ```json
  {
    "schema_version": "1.0",
    "id": "L1_01",
    "level": "L1",
    "title": "Hello Milo",
    "lesson_type": "standard_25m",
    "duration": 1500,
    "video_url": "https://test-streams.mux.dev/x36xhzz/x36xhzz.m3u8",
    "character_default": "milo",
    "bgm": { "url": "", "normal_volume": 0.3, "ducking_volume": 0.08 },
    "vocab_list": [
      { "vocab_id": "V_HELLO", "word": "hello", "phonetic": "/həˈləʊ/", "meaning_zh": "你好", "image_url": "", "audio_url": "" }
    ],
    "grammar_points": [
      { "grammar_id": "G_GREET_01", "pattern": "Hello, I am ...", "example": "Hello, I am Milo!" }
    ],
    "steps": [
      {
        "step_index": 1,
        "step_id": "L1_01_S1",
        "type": "warmup_video",
        "title": "1. Warm Up",
        "duration": 120,
        "resource_url": "https://test-streams.mux.dev/x36xhzz/x36xhzz.m3u8",
        "subtitle_vtt": "WEBVTT...",
        "allow_speed": [0.75, 1.0],
        "interactions": []
      }
    ],
    "progress": {
      "current_step": 1,
      "play_seconds": 0,
      "completed_interactions": [],
      "status": "in_progress",
      "updated_at": ""
    }
  }
  ```

---

## 5. 上报课程学习进度 `POST /api/v1/lessons/{id}/progress`

需携带 Bearer JWT。Upsert 用户在 `lesson_progress` 表中的 Step、播放秒数、已完成互动点与完课状态。

- **请求体**:
  ```json
  {
    "current_step": 2,
    "play_seconds": 14,
    "completed_interactions": ["INT_L1_01_Q1"],
    "status": "in_progress"
  }
  ```
- **响应 `200 OK`**:
  ```json
  {
    "current_step": 2,
    "play_seconds": 14,
    "completed_interactions": ["INT_L1_01_Q1"],
    "status": "in_progress",
    "updated_at": "2026-12-10T12:15:00Z"
  }
  ```
