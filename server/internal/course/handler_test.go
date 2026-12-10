package course

import (
	"bytes"
	"context"
	"encoding/json"
	"fmt"
	"net/http"
	"net/http/httptest"
	"testing"
	"time"

	"lingua_adventure/server/internal/auth"
	"lingua_adventure/server/internal/common"

	"github.com/gin-gonic/gin"
)

type fakeCourseRepo struct {
	lessons  []Lesson
	progress map[string]LessonProgress
}

func newFakeCourseRepo(lessons []Lesson) *fakeCourseRepo {
	return &fakeCourseRepo{
		lessons:  lessons,
		progress: make(map[string]LessonProgress),
	}
}

func (f *fakeCourseRepo) ListLessons(_ context.Context) ([]Lesson, error) {
	return f.lessons, nil
}

func (f *fakeCourseRepo) GetLessonByID(_ context.Context, id string) (Lesson, error) {
	for _, l := range f.lessons {
		if l.ID == id {
			return l, nil
		}
	}
	return Lesson{}, ErrLessonNotFound
}

func (f *fakeCourseRepo) GetLessonProgress(_ context.Context, userID uint64, lessonID string) (*LessonProgress, error) {
	key := fmt.Sprintf("%d:%s", userID, lessonID)
	p, ok := f.progress[key]
	if !ok {
		return nil, nil
	}
	return &p, nil
}

func (f *fakeCourseRepo) UpsertLessonProgress(_ context.Context, p LessonProgress) (LessonProgress, error) {
	p.UpdatedAt = time.Now().UTC()
	key := fmt.Sprintf("%d:%s", p.UserID, p.LessonID)
	f.progress[key] = p
	return p, nil
}

func TestListLevelsGetLessonAndProgressUpsert(t *testing.T) {
	gin.SetMode(gin.TestMode)
	ossClient := common.NewOSSClient(common.OSSConfig{})
	seeds, err := DefaultSeedLessons(ossClient)
	if err != nil {
		t.Fatalf("DefaultSeedLessons() error: %v", err)
	}
	repo := newFakeCourseRepo(seeds)
	handler := NewHandler(repo, ossClient)

	r := gin.New()
	r.Use(func(c *gin.Context) {
		c.Set(auth.ContextUserIDKey, uint64(42))
		c.Next()
	})
	r.GET("/api/v1/courses/levels", handler.ListLevels)
	r.GET("/api/v1/lessons/:id", handler.GetLessonDetail)
	r.POST("/api/v1/lessons/:id/progress", handler.UpdateProgress)
	r.POST("/api/v1/speech/score", handler.ScoreSpeech)

	// 1. GET /api/v1/courses/levels
	recLevels := httptest.NewRecorder()
	r.ServeHTTP(recLevels, httptest.NewRequest(http.MethodGet, "/api/v1/courses/levels", nil))
	if recLevels.Code != http.StatusOK {
		t.Fatalf("expected 200 OK for levels, got %d", recLevels.Code)
	}

	var levelsResp LevelsResponse
	if err := json.Unmarshal(recLevels.Body.Bytes(), &levelsResp); err != nil {
		t.Fatalf("decode levels response: %v", err)
	}
	if len(levelsResp.Levels[0].Lessons) != 12 {
		t.Fatalf("expected 12 seeded L1 lessons, got %d", len(levelsResp.Levels[0].Lessons))
	}

	// 5. POST /api/v1/speech/score (<450ms -> <60, >=900ms -> >=85)
	lowBody, _ := json.Marshal(SpeechScoreRequest{TargetText: "sun", AudioDurationMs: 200})
	reqLow := httptest.NewRequest(http.MethodPost, "/api/v1/speech/score", bytes.NewReader(lowBody))
	reqLow.Header.Set("Content-Type", "application/json")
	recLow := httptest.NewRecorder()
	r.ServeHTTP(recLow, reqLow)
	if recLow.Code != http.StatusOK {
		t.Fatalf("POST /api/v1/speech/score low = %d", recLow.Code)
	}
	var lowResp SpeechScoreResponse
	_ = json.Unmarshal(recLow.Body.Bytes(), &lowResp)
	if lowResp.Passed || lowResp.Score >= 60 {
		t.Fatalf("expected short audio score < 60, got %+v", lowResp)
	}

	okBody, _ := json.Marshal(SpeechScoreRequest{TargetText: "sun", AudioDurationMs: 1100})
	reqOK := httptest.NewRequest(http.MethodPost, "/api/v1/speech/score", bytes.NewReader(okBody))
	reqOK.Header.Set("Content-Type", "application/json")
	recOK := httptest.NewRecorder()
	r.ServeHTTP(recOK, reqOK)
	var okResp SpeechScoreResponse
	_ = json.Unmarshal(recOK.Body.Bytes(), &okResp)
	if !okResp.Passed || okResp.Score < 85 || okResp.Stars != 3 {
		t.Fatalf("expected good audio score >= 85 with 3 stars, got %+v", okResp)
	}

	// 2. GET /api/v1/lessons/L1_01 (initial default progress)
	recLesson := httptest.NewRecorder()
	r.ServeHTTP(recLesson, httptest.NewRequest(http.MethodGet, "/api/v1/lessons/L1_01", nil))
	if recLesson.Code != http.StatusOK {
		t.Fatalf("expected 200 OK for lesson detail, got %d", recLesson.Code)
	}

	var detail LessonDetailResponse
	if err := json.Unmarshal(recLesson.Body.Bytes(), &detail); err != nil {
		t.Fatalf("decode detail: %v", err)
	}
	if detail.SchemaVersion != "1.0" || len(detail.Steps) != 5 {
		t.Fatalf("expected SchemaVersion 1.0 with 5 steps, got %q (%d steps)", detail.SchemaVersion, len(detail.Steps))
	}
	if detail.Progress.CurrentStep != 1 || detail.Progress.PlaySeconds != 0 {
		t.Fatalf("expected default progress step=1 sec=0, got %+v", detail.Progress)
	}

	// 3. POST /api/v1/lessons/L1_01/progress
	progBody, _ := json.Marshal(UpdateProgressRequest{
		CurrentStep:           2,
		PlaySeconds:           14,
		CompletedInteractions: []string{"INT_L1_01_Q1"},
		Status:                "in_progress",
	})
	reqPost := httptest.NewRequest(http.MethodPost, "/api/v1/lessons/L1_01/progress", bytes.NewReader(progBody))
	reqPost.Header.Set("Content-Type", "application/json")
	recPost := httptest.NewRecorder()
	r.ServeHTTP(recPost, reqPost)
	if recPost.Code != http.StatusOK {
		t.Fatalf("POST progress = %d: %s", recPost.Code, recPost.Body.String())
	}

	// 4. Re-fetch GET /api/v1/lessons/L1_01 -> reflects saved progress
	recLesson2 := httptest.NewRecorder()
	r.ServeHTTP(recLesson2, httptest.NewRequest(http.MethodGet, "/api/v1/lessons/L1_01", nil))
	var detail2 LessonDetailResponse
	_ = json.Unmarshal(recLesson2.Body.Bytes(), &detail2)
	if detail2.Progress.CurrentStep != 2 || detail2.Progress.PlaySeconds != 14 {
		t.Fatalf("expected persisted progress step=2 sec=14, got %+v", detail2.Progress)
	}
	if len(detail2.Progress.CompletedInteractions) != 1 || detail2.Progress.CompletedInteractions[0] != "INT_L1_01_Q1" {
		t.Fatalf("expected persisted completed_interactions, got %v", detail2.Progress.CompletedInteractions)
	}
}

func TestAllSprint3LessonsHaveFullStepsAndWords(t *testing.T) {
	ossClient := common.NewOSSClient(common.OSSConfig{})
	seeds, err := DefaultSeedLessons(ossClient)
	if err != nil {
		t.Fatalf("DefaultSeedLessons() error: %v", err)
	}
	if len(seeds) != 12 {
		t.Fatalf("expected 12 lessons, got %d", len(seeds))
	}

	expectedTitles := map[string]string{
		"L1_03": "Farm Animals",
		"L1_04": "Colors Around Us",
		"L1_05": "Count With Milo",
		"L1_06": "Happy Family",
		"L1_07": "Yummy Fruits",
		"L1_08": "My Classroom",
		"L1_09": "Weather Fun",
		"L1_10": "Play With Toys",
		"L1_11": "Body & Move",
		"L1_12": "Bedtime Story",
	}

	for _, l := range seeds {
		if wantTitle, ok := expectedTitles[l.ID]; ok {
			if l.Title != wantTitle {
				t.Fatalf("%s title = %q, want %q", l.ID, l.Title, wantTitle)
			}
		}
		var schema LessonSchemaV1
		if err := json.Unmarshal([]byte(l.StepsJSON), &schema); err != nil {
			t.Fatalf("unmarshal %s steps_json: %v", l.ID, err)
		}
		if len(schema.Steps) != 5 {
			t.Fatalf("%s expected 5 steps, got %d", l.ID, len(schema.Steps))
		}
		if l.ID != "L1_01" && len(schema.VocabList) < 4 {
			t.Fatalf("%s expected >= 4 vocab words, got %d", l.ID, len(schema.VocabList))
		}
	}
}
