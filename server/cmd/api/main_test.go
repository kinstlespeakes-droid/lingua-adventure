package main

import (
	"bytes"
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"net/http"
	"net/http/httptest"
	"testing"
	"time"

	"lingua_adventure/server/internal/auth"
	"lingua_adventure/server/internal/common"
	"lingua_adventure/server/internal/course"
	"lingua_adventure/server/internal/dialogue"
	"lingua_adventure/server/internal/pronunciation"
	"lingua_adventure/server/internal/tts"
)

type memUserRepo struct {
	users map[string]auth.User
}

func (m *memUserRepo) FindOrCreateByPhone(_ context.Context, phone string) (auth.User, error) {
	if u, ok := m.users[phone]; ok {
		return u, nil
	}
	u := auth.User{ID: uint64(len(m.users) + 1), Phone: phone, Nickname: "Explorer", Stars: 15, CreatedAt: time.Now().UTC()}
	m.users[phone] = u
	return u, nil
}

func (m *memUserRepo) GetStars(_ context.Context, userID uint64) (int, error) {
	for _, u := range m.users {
		if u.ID == userID {
			return u.Stars, nil
		}
	}
	return 15, nil
}

func (m *memUserRepo) SaveStars(_ context.Context, userID uint64, stars int) (int, error) {
	for phone, u := range m.users {
		if u.ID == userID {
			u.Stars = stars
			m.users[phone] = u
			return stars, nil
		}
	}
	return stars, nil
}

type memTokenStore struct {
	tokens map[uint64]string
}

func (m *memTokenStore) SaveToken(_ context.Context, userID uint64, token string, _ time.Duration) error {
	m.tokens[userID] = token
	return nil
}

func (m *memTokenStore) GetToken(_ context.Context, userID uint64) (string, error) {
	t, ok := m.tokens[userID]
	if !ok {
		return "", errors.New("missing token")
	}
	return t, nil
}

type memCourseRepo struct {
	lessons  []course.Lesson
	progress map[string]course.LessonProgress
}

func (m *memCourseRepo) ListLessons(_ context.Context) ([]course.Lesson, error) {
	return m.lessons, nil
}

func (m *memCourseRepo) GetLessonByID(_ context.Context, id string) (course.Lesson, error) {
	for _, l := range m.lessons {
		if l.ID == id {
			return l, nil
		}
	}
	return course.Lesson{}, course.ErrLessonNotFound
}

func (m *memCourseRepo) GetLessonProgress(_ context.Context, userID uint64, lessonID string) (*course.LessonProgress, error) {
	p, ok := m.progress[fmt.Sprintf("%d:%s", userID, lessonID)]
	if !ok {
		return nil, nil
	}
	return &p, nil
}

func (m *memCourseRepo) UpsertLessonProgress(_ context.Context, p course.LessonProgress) (course.LessonProgress, error) {
	p.UpdatedAt = time.Now().UTC()
	m.progress[fmt.Sprintf("%d:%s", p.UserID, p.LessonID)] = p
	return p, nil
}

func TestRouterEndToEndFlow(t *testing.T) {
	ossClient := common.NewOSSClient(common.OSSConfig{})
	seeds, err := course.DefaultSeedLessons(ossClient)
	if err != nil {
		t.Fatalf("DefaultSeedLessons() error: %v", err)
	}
	authSvc := auth.NewService(&memUserRepo{users: map[string]auth.User{}}, &memTokenStore{tokens: map[uint64]string{}}, "e2e-secret", 168)
	authHandler := auth.NewHandler(authSvc)
	courseHandler := course.NewHandler(&memCourseRepo{lessons: seeds, progress: map[string]course.LessonProgress{}}, ossClient)
	dialogueSvc, err := dialogue.NewService()
	if err != nil {
		t.Fatalf("dialogue.NewService() error: %v", err)
	}
	dialogueHandler := dialogue.NewHandler(dialogueSvc)
	pronunciationHandler := pronunciation.NewHandler(pronunciation.NewService())
	ttsHandler := tts.NewHandler(tts.NewService("http://localhost:8080"))

	r := NewRouter(authSvc, authHandler, courseHandler, dialogueHandler, pronunciationHandler, ttsHandler, "*")

	// 1. GET /health + CORS headers
	recHealth := httptest.NewRecorder()
	reqHealth := httptest.NewRequest(http.MethodGet, "/health", nil)
	reqHealth.Header.Set("Origin", "http://localhost:3000")
	r.ServeHTTP(recHealth, reqHealth)
	if recHealth.Code != http.StatusOK {
		t.Fatalf("GET /health = %d, want 200", recHealth.Code)
	}
	if recHealth.Header().Get("Access-Control-Allow-Origin") != "*" {
		t.Fatalf("expected CORS header *, got %q", recHealth.Header().Get("Access-Control-Allow-Origin"))
	}

	// 2. Protected route without token -> 401
	recUnauth := httptest.NewRecorder()
	r.ServeHTTP(recUnauth, httptest.NewRequest(http.MethodGet, "/api/v1/courses/levels", nil))
	if recUnauth.Code != http.StatusUnauthorized {
		t.Fatalf("GET /api/v1/courses/levels without auth = %d, want 401", recUnauth.Code)
	}

	// 3. POST /api/v1/auth/login -> 200 + token
	loginBody, _ := json.Marshal(map[string]string{"phone": "13900139000", "code": "123456"})
	loginReq := httptest.NewRequest(http.MethodPost, "/api/v1/auth/login", bytes.NewReader(loginBody))
	loginReq.Header.Set("Content-Type", "application/json")
	recLogin := httptest.NewRecorder()
	r.ServeHTTP(recLogin, loginReq)
	if recLogin.Code != http.StatusOK {
		t.Fatalf("POST /api/v1/auth/login = %d, want 200", recLogin.Code)
	}

	var loginResp auth.LoginResponse
	if err := json.Unmarshal(recLogin.Body.Bytes(), &loginResp); err != nil {
		t.Fatalf("decode login response: %v", err)
	}

	// 4. POST /api/v1/lessons/L1_01/progress -> 200
	progBody, _ := json.Marshal(map[string]any{
		"current_step":           2,
		"play_seconds":           7,
		"completed_interactions": []string{"INT_L1_01_Q1"},
		"status":                 "in_progress",
	})
	progReq := httptest.NewRequest(http.MethodPost, "/api/v1/lessons/L1_01/progress", bytes.NewReader(progBody))
	progReq.Header.Set("Authorization", "Bearer "+loginResp.Token)
	progReq.Header.Set("Content-Type", "application/json")
	recProg := httptest.NewRecorder()
	r.ServeHTTP(recProg, progReq)
	if recProg.Code != http.StatusOK {
		t.Fatalf("POST /api/v1/lessons/L1_01/progress = %d: %s", recProg.Code, recProg.Body.String())
	}

	// 5. GET /api/v1/lessons/L1_01 with Bearer token -> 200 with progress
	lessonReq := httptest.NewRequest(http.MethodGet, "/api/v1/lessons/L1_01", nil)
	lessonReq.Header.Set("Authorization", "Bearer "+loginResp.Token)
	recLesson := httptest.NewRecorder()
	r.ServeHTTP(recLesson, lessonReq)
	if recLesson.Code != http.StatusOK {
		t.Fatalf("GET /api/v1/lessons/L1_01 = %d, want 200", recLesson.Code)
	}
}
