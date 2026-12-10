package pronunciation

import (
	"context"
	"encoding/base64"
	"os"
	"strings"
)

// WordFeedback represents per-word pronunciation evaluation color and score.
type WordFeedback struct {
	Word  string `json:"word"`
	Color string `json:"color"`
	Score int    `json:"score"`
}

// ScoreResponse matches POST /api/v1/pronunciation/score contract.
type ScoreResponse struct {
	Score    int            `json:"score"`
	Feedback []WordFeedback `json:"feedback"`
}

type Service struct {
	xunfeiAppID     string
	xunfeiAPIKey    string
	xunfeiAPISecret string
}

func NewService() *Service {
	return &Service{
		xunfeiAppID:     os.Getenv("XUNFEI_APP_ID"),
		xunfeiAPIKey:    os.Getenv("XUNFEI_API_KEY"),
		xunfeiAPISecret: os.Getenv("XUNFEI_API_SECRET"),
	}
}

func (s *Service) HasXunfeiKeys() bool {
	return strings.TrimSpace(s.xunfeiAppID) != "" &&
		strings.TrimSpace(s.xunfeiAPIKey) != "" &&
		strings.TrimSpace(s.xunfeiAPISecret) != ""
}

// Score evaluates audio bytes (or base64 audio) against target text using Xunfei ISE or deterministic mock.
func (s *Service) Score(_ context.Context, wordText string, audioBytes []byte) ScoreResponse {
	// TODO: 换真 Key (invoke Xunfei ISE WebSocket/HTTP API when s.HasXunfeiKeys() is true)
	_ = s.HasXunfeiKeys()

	words := strings.Fields(strings.TrimSpace(wordText))
	if len(words) == 0 {
		words = []string{"sun"}
	}

	var baseScore int
	var sum int
	for _, b := range audioBytes {
		sum += int(b)
	}
	switch {
	case len(audioBytes) < 1200:
		baseScore = 38 + (len(audioBytes)+sum)%20 // 38..57 (< 60)
	case len(audioBytes) < 2400:
		baseScore = 66 + (len(audioBytes)+sum)%18 // 66..83
	default:
		baseScore = 86 + (len(audioBytes)+sum)%12 // 86..97 (> 85)
	}

	feedback := make([]WordFeedback, 0, len(words))
	total := 0
	for i, w := range words {
		clean := strings.Trim(w, ",.!?;:\"'")
		if clean == "" {
			clean = w
		}
		wordScore := baseScore
		if len(words) > 1 && baseScore >= 70 && i%2 == 1 {
			wordScore = baseScore - 4
		}
		color := "green"
		if wordScore < 60 {
			color = "red"
		}
		feedback = append(feedback, WordFeedback{
			Word:  clean,
			Color: color,
			Score: wordScore,
		})
		total += wordScore
	}

	avg := total / len(feedback)
	return ScoreResponse{
		Score:    avg,
		Feedback: feedback,
	}
}

// DecodeBase64Audio decodes base64 audio payload, tolerating optional data URL prefix.
func DecodeBase64Audio(raw string) []byte {
	trimmed := strings.TrimSpace(raw)
	if idx := strings.Index(trimmed, ","); idx >= 0 && strings.Contains(trimmed[:idx], "base64") {
		trimmed = trimmed[idx+1:]
	}
	decoded, err := base64.StdEncoding.DecodeString(trimmed)
	if err != nil {
		return []byte(trimmed)
	}
	return decoded
}
