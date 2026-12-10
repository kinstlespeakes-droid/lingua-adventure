package course

import (
	"encoding/json"
	"errors"
	"net/http"
	"time"

	"lingua_adventure/server/internal/auth"
	"lingua_adventure/server/internal/common"

	"github.com/gin-gonic/gin"
)

// Handler exposes HTTP endpoints for course levels, lesson details, and progress tracking.
type Handler struct {
	repo      Repository
	ossClient *common.OSSClient
}

func NewHandler(repo Repository, ossClient *common.OSSClient) *Handler {
	return &Handler{
		repo:      repo,
		ossClient: ossClient,
	}
}

// ListLevels handles GET /api/v1/courses/levels and returns L1-L2 structure.
func (h *Handler) ListLevels(c *gin.Context) {
	lessons, err := h.repo.ListLessons(c.Request.Context())
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "failed_to_load_levels"})
		return
	}

	grouped := map[string][]LessonSummary{
		"L1": {},
		"L2": {},
	}
	for _, l := range lessons {
		lessonType := "standard_25m"
		var schema LessonSchemaV1
		if err := json.Unmarshal([]byte(l.StepsJSON), &schema); err == nil && schema.LessonType != "" {
			lessonType = schema.LessonType
		}
		summary := LessonSummary{
			ID:         l.ID,
			Level:      l.Level,
			Title:      l.Title,
			LessonType: lessonType,
			Duration:   l.Duration,
		}
		if _, ok := grouped[l.Level]; ok {
			grouped[l.Level] = append(grouped[l.Level], summary)
		}
	}

	// TODO(sprint3): load level metadata and L2+ lessons dynamically from courses table.
	resp := LevelsResponse{
		Levels: []CourseLevel{
			{
				Level:   "L1",
				Title:   "Level 1 - Starter",
				Lessons: grouped["L1"],
			},
			{
				Level:   "L2",
				Title:   "Level 2 - Explorer",
				Lessons: grouped["L2"],
			},
		},
	}

	c.JSON(http.StatusOK, resp)
}

// GetLessonDetail handles GET /api/v1/lessons/:id returning LessonSchemaV1 + user progress.
func (h *Handler) GetLessonDetail(c *gin.Context) {
	lessonID := c.Param("id")
	lesson, err := h.repo.GetLessonByID(c.Request.Context(), lessonID)
	if err != nil {
		if errors.Is(err, ErrLessonNotFound) {
			c.JSON(http.StatusNotFound, gin.H{"error": "lesson_not_found"})
			return
		}
		c.JSON(http.StatusInternalServerError, gin.H{"error": "failed_to_load_lesson"})
		return
	}

	var schema LessonSchemaV1
	if err := json.Unmarshal([]byte(lesson.StepsJSON), &schema); err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "invalid_lesson_schema"})
		return
	}

	videoURL := lesson.VideoURL
	if h.ossClient != nil {
		videoURL = h.ossClient.ResolveVideoURL(lesson.VideoURL, "")
	}
	for i := range schema.Steps {
		if videoRequiredStepTypes[schema.Steps[i].Type] && h.ossClient != nil {
			schema.Steps[i].ResourceURL = h.ossClient.ResolveVideoURL(schema.Steps[i].ResourceURL, "")
		}
	}

	progress := ProgressPayload{
		CurrentStep:           1,
		PlaySeconds:           0,
		CompletedInteractions: []string{},
		Status:                "in_progress",
		UpdatedAt:             "",
	}
	if userID := extractUserID(c); userID > 0 {
		progRow, err := h.repo.GetLessonProgress(c.Request.Context(), userID, lessonID)
		if err != nil {
			c.JSON(http.StatusInternalServerError, gin.H{"error": "failed_to_load_progress"})
			return
		}
		if progRow != nil {
			progress = toProgressPayload(*progRow)
		}
	}

	c.JSON(http.StatusOK, LessonDetailResponse{
		SchemaVersion:    schema.SchemaVersion,
		ID:               lesson.ID,
		Level:            lesson.Level,
		Title:            lesson.Title,
		LessonType:       schema.LessonType,
		Duration:         lesson.Duration,
		VideoURL:         videoURL,
		CharacterDefault: schema.CharacterDefault,
		BGM:              schema.BGM,
		VocabList:        schema.VocabList,
		GrammarPoints:    schema.GrammarPoints,
		Steps:            schema.Steps,
		Progress:         progress,
	})
}

// UpdateProgress handles POST /api/v1/lessons/:id/progress (JWT protected).
func (h *Handler) UpdateProgress(c *gin.Context) {
	userID := extractUserID(c)
	if userID == 0 {
		c.JSON(http.StatusUnauthorized, gin.H{"error": "unauthorized"})
		return
	}

	lessonID := c.Param("id")
	if _, err := h.repo.GetLessonByID(c.Request.Context(), lessonID); err != nil {
		if errors.Is(err, ErrLessonNotFound) {
			c.JSON(http.StatusNotFound, gin.H{"error": "lesson_not_found"})
			return
		}
		c.JSON(http.StatusInternalServerError, gin.H{"error": "failed_to_load_lesson"})
		return
	}

	var req UpdateProgressRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": "invalid_progress_payload"})
		return
	}

	status := req.Status
	if status != "completed" {
		status = "in_progress"
	}
	completed := req.CompletedInteractions
	if completed == nil {
		completed = []string{}
	}
	completedJSON, _ := json.Marshal(completed)

	saved, err := h.repo.UpsertLessonProgress(c.Request.Context(), LessonProgress{
		UserID:                userID,
		LessonID:              lessonID,
		CurrentStep:           req.CurrentStep,
		PlaySeconds:           req.PlaySeconds,
		CompletedInteractions: string(completedJSON),
		Status:                status,
	})
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "failed_to_save_progress"})
		return
	}

	c.JSON(http.StatusOK, toProgressPayload(saved))
}

// ScoreSpeech handles POST /api/v1/speech/score (JWT protected).
func (h *Handler) ScoreSpeech(c *gin.Context) {
	var req SpeechScoreRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": "invalid_speech_payload"})
		return
	}

	// TODO(sprint4): integrate Xunfei ISE streaming pronunciation assessment SDK.
	var score, stars int
	var passed bool
	var feedback string

	switch {
	case req.AudioDurationMs < 450:
		score = 45
		stars = 0
		passed = false
		feedback = "声音太短啦，低于 60 分，按住再读一次哦！"
	case req.AudioDurationMs < 900:
		score = 76
		stars = 2
		passed = true
		feedback = "不错哦！继续大声跟读！"
	default:
		score = 92
		stars = 3
		passed = true
		feedback = "太棒了！发音非常标准！"
	}

	c.JSON(http.StatusOK, SpeechScoreResponse{
		Score:    score,
		Stars:    stars,
		Passed:   passed,
		Feedback: feedback,
	})
}

func extractUserID(c *gin.Context) uint64 {
	raw, exists := c.Get(auth.ContextUserIDKey)
	if !exists {
		return 0
	}
	uid, _ := raw.(uint64)
	return uid
}

func toProgressPayload(p LessonProgress) ProgressPayload {
	completed := make([]string, 0)
	if p.CompletedInteractions != "" {
		_ = json.Unmarshal([]byte(p.CompletedInteractions), &completed)
	}
	return ProgressPayload{
		CurrentStep:           p.CurrentStep,
		PlaySeconds:           p.PlaySeconds,
		CompletedInteractions: completed,
		Status:                p.Status,
		UpdatedAt:             p.UpdatedAt.UTC().Format(time.RFC3339),
	}
}
