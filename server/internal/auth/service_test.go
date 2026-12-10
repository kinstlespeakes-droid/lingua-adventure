package auth

import (
	"bytes"
	"context"
	"encoding/json"
	"errors"
	"net/http"
	"net/http/httptest"
	"testing"
	"time"

	"github.com/gin-gonic/gin"
)

type fakeUserRepo struct {
	users  map[string]User
	nextID uint64
}

func newFakeUserRepo() *fakeUserRepo {
	return &fakeUserRepo{users: make(map[string]User), nextID: 1}
}

func (f *fakeUserRepo) FindOrCreateByPhone(_ context.Context, phone string) (User, error) {
	if u, ok := f.users[phone]; ok {
		return u, nil
	}
	u := User{
		ID:        f.nextID,
		Phone:     phone,
		Nickname:  "Explorer_" + phone[len(phone)-4:],
		Stars:     15,
		CreatedAt: time.Now().UTC(),
	}
	f.nextID++
	f.users[phone] = u
	return u, nil
}

func (f *fakeUserRepo) GetStars(_ context.Context, userID uint64) (int, error) {
	for _, u := range f.users {
		if u.ID == userID {
			return u.Stars, nil
		}
	}
	return 15, nil
}

func (f *fakeUserRepo) SaveStars(_ context.Context, userID uint64, stars int) (int, error) {
	for phone, u := range f.users {
		if u.ID == userID {
			u.Stars = stars
			f.users[phone] = u
			return stars, nil
		}
	}
	return stars, nil
}

type fakeTokenStore struct {
	tokens map[uint64]string
}

func newFakeTokenStore() *fakeTokenStore {
	return &fakeTokenStore{tokens: make(map[uint64]string)}
}

func (f *fakeTokenStore) SaveToken(_ context.Context, userID uint64, token string, _ time.Duration) error {
	f.tokens[userID] = token
	return nil
}

func (f *fakeTokenStore) GetToken(_ context.Context, userID uint64) (string, error) {
	tok, ok := f.tokens[userID]
	if !ok {
		return "", errors.New("not found")
	}
	return tok, nil
}

func TestLoginAndVerifyToken(t *testing.T) {
	gin.SetMode(gin.TestMode)
	repo := newFakeUserRepo()
	store := newFakeTokenStore()
	svc := NewService(repo, store, "test-jwt-secret-key", 168)
	handler := NewHandler(svc)

	r := gin.New()
	r.POST("/api/v1/auth/login", handler.Login)

	body, _ := json.Marshal(map[string]string{
		"phone": "13800138000",
		"code":  "123456",
	})
	req := httptest.NewRequest(http.MethodPost, "/api/v1/auth/login", bytes.NewReader(body))
	req.Header.Set("Content-Type", "application/json")
	rec := httptest.NewRecorder()
	r.ServeHTTP(rec, req)

	if rec.Code != http.StatusOK {
		t.Fatalf("expected 200 OK, got %d: %s", rec.Code, rec.Body.String())
	}

	var resp LoginResponse
	if err := json.Unmarshal(rec.Body.Bytes(), &resp); err != nil {
		t.Fatalf("failed to decode response: %v", err)
	}
	if resp.Token == "" {
		t.Fatal("expected non-empty JWT token")
	}
	if resp.User.Phone != "13800138000" {
		t.Fatalf("expected phone 13800138000, got %s", resp.User.Phone)
	}

	// Verify 7-day expiry approximately (168h +/- 5m)
	diff := time.Until(time.Unix(resp.ExpiresAt, 0))
	if diff < 167*time.Hour || diff > 169*time.Hour {
		t.Fatalf("expected ~168h expiry, got %v", diff)
	}

	claims, err := svc.VerifyToken(context.Background(), resp.Token)
	if err != nil {
		t.Fatalf("VerifyToken() failed: %v", err)
	}
	if claims.UserID != resp.User.ID {
		t.Fatalf("expected user_id %d, got %d", resp.User.ID, claims.UserID)
	}
}

func TestLoginRejectsWrongCode(t *testing.T) {
	gin.SetMode(gin.TestMode)
	svc := NewService(newFakeUserRepo(), newFakeTokenStore(), "test-jwt-secret-key", 168)
	handler := NewHandler(svc)

	r := gin.New()
	r.POST("/api/v1/auth/login", handler.Login)

	body, _ := json.Marshal(map[string]string{
		"phone": "13800138000",
		"code":  "000000",
	})
	req := httptest.NewRequest(http.MethodPost, "/api/v1/auth/login", bytes.NewReader(body))
	req.Header.Set("Content-Type", "application/json")
	rec := httptest.NewRecorder()
	r.ServeHTTP(rec, req)

	if rec.Code != http.StatusUnauthorized {
		t.Fatalf("expected 401 Unauthorized, got %d", rec.Code)
	}
}
