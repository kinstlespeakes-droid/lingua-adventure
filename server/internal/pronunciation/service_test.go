package pronunciation

import (
	"bytes"
	"encoding/base64"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"testing"

	"github.com/gin-gonic/gin"
)

func TestPronunciationScoreJSONGreenAndRed(t *testing.T) {
	gin.SetMode(gin.TestMode)
	svc := NewService()
	handler := NewHandler(svc)

	r := gin.New()
	r.POST("/api/v1/pronunciation/score", handler.Score)

	// 1. Good audio (>=2400 bytes) -> green >= 85
	goodBytes := bytes.Repeat([]byte{0x42}, 3000)
	bodyGood, _ := json.Marshal(map[string]string{
		"word":  "sun",
		"audio": base64.StdEncoding.EncodeToString(goodBytes),
	})
	reqGood := httptest.NewRequest(http.MethodPost, "/api/v1/pronunciation/score", bytes.NewReader(bodyGood))
	reqGood.Header.Set("Content-Type", "application/json")
	recGood := httptest.NewRecorder()
	r.ServeHTTP(recGood, reqGood)

	if recGood.Code != http.StatusOK {
		t.Fatalf("expected 200 OK, got %d", recGood.Code)
	}
	var respGood ScoreResponse
	_ = json.Unmarshal(recGood.Body.Bytes(), &respGood)
	if respGood.Score <= 85 || len(respGood.Feedback) != 1 || respGood.Feedback[0].Color != "green" {
		t.Fatalf("expected high green score, got %+v", respGood)
	}

	// 2. Short audio (<1200 bytes) -> red < 60
	shortBytes := bytes.Repeat([]byte{0x10}, 200)
	bodyShort, _ := json.Marshal(map[string]string{
		"word":  "sun",
		"audio": base64.StdEncoding.EncodeToString(shortBytes),
	})
	reqShort := httptest.NewRequest(http.MethodPost, "/api/v1/pronunciation/score", bytes.NewReader(bodyShort))
	reqShort.Header.Set("Content-Type", "application/json")
	recShort := httptest.NewRecorder()
	r.ServeHTTP(recShort, reqShort)

	var respShort ScoreResponse
	_ = json.Unmarshal(recShort.Body.Bytes(), &respShort)
	if respShort.Score >= 60 || len(respShort.Feedback) != 1 || respShort.Feedback[0].Color != "red" {
		t.Fatalf("expected low red score, got %+v", respShort)
	}

	// 3. Different audio lengths yield varying scores (not hardcoded 88)
	goodBytes2 := bytes.Repeat([]byte{0x55}, 3217)
	bodyGood2, _ := json.Marshal(map[string]string{
		"word":  "sun",
		"audio": base64.StdEncoding.EncodeToString(goodBytes2),
	})
	reqGood2 := httptest.NewRequest(http.MethodPost, "/api/v1/pronunciation/score", bytes.NewReader(bodyGood2))
	reqGood2.Header.Set("Content-Type", "application/json")
	recGood2 := httptest.NewRecorder()
	r.ServeHTTP(recGood2, reqGood2)
	var respGood2 ScoreResponse
	_ = json.Unmarshal(recGood2.Body.Bytes(), &respGood2)
	if respGood2.Score == respGood.Score {
		t.Fatalf("expected varying score for different audio frames, both got %d", respGood2.Score)
	}
}
