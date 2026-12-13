package pronunciation

import (
	"context"
	"encoding/base64"
	"os"
	"strings"
)

// PhonemeFeedback reserves phoneme-level scoring details for real ISE integration.
type PhonemeFeedback struct {
	Phoneme    string `json:"phoneme"`
	Score      int    `json:"score"`
	Suggestion string `json:"suggestion,omitempty"`
}

// WordFeedback represents per-word pronunciation evaluation color, score, and phoneme breakdown.
type WordFeedback struct {
	Word     string            `json:"word"`
	Color    string            `json:"color"`
	Score    int               `json:"score"`
	Phonemes []PhonemeFeedback `json:"phonemes,omitempty"`
}

// ScoreResponse matches POST /api/v1/pronunciation/score contract.
type ScoreResponse struct {
	Score    int            `json:"score"`
	Feedback []WordFeedback `json:"feedback"`
	IsMock   bool           `json:"is_mock"`
}

// PronunciationProvider abstracts speech pronunciation scoring backends (Mock vs Xunfei ISE).
type PronunciationProvider interface {
	Score(ctx context.Context, wordText string, audioBytes []byte) ScoreResponse
}

// MockProvider scores audio deterministically by byte length/features when no ISE key is configured.
// TODO: 换真 Key — 当前无讯飞 ISE 密钥时仅按音频字节长度做 Mock 估算；
// 接入真实讯飞 ISE 语音评测时，必须按真实音频语音内容、声韵母与流利度打分，严禁按字节长度估算。
type MockProvider struct{}

func (p *MockProvider) Score(_ context.Context, wordText string, audioBytes []byte) ScoreResponse {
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
		suggestion := ""
		if wordScore < 60 {
			color = "red"
			suggestion = "口型再张大一点，慢速再读一遍哦"
		}
		phonemes := buildPlaceholderPhonemes(clean, wordScore, suggestion)
		feedback = append(feedback, WordFeedback{
			Word:     clean,
			Color:    color,
			Score:    wordScore,
			Phonemes: phonemes,
		})
		total += wordScore
	}

	avg := total / len(feedback)
	return ScoreResponse{
		Score:    avg,
		Feedback: feedback,
		IsMock:   true,
	}
}

func buildPlaceholderPhonemes(word string, score int, suggestion string) []PhonemeFeedback {
	lower := strings.ToLower(word)
	if len(lower) == 0 {
		return nil
	}
	out := make([]PhonemeFeedback, 0, len(lower))
	for i, r := range lower {
		if r < 'a' || r > 'z' {
			continue
		}
		phScore := score
		if i%2 == 1 && score > 10 {
			phScore = score - 2
		}
		out = append(out, PhonemeFeedback{
			Phoneme:    "/" + string(r) + "/",
			Score:      phScore,
			Suggestion: suggestion,
		})
	}
	return out
}

// XunfeiISEProvider is the production stub for Xunfei ISE speech evaluation.
// TODO: 换真 Key — 实现讯飞 ISE WebSocket/HTTP 评测签名与 XML 结果解析，替换 fallback 调用。
type XunfeiISEProvider struct {
	appID     string
	apiKey    string
	apiSecret string
	fallback  MockProvider
}

func (p *XunfeiISEProvider) Score(ctx context.Context, wordText string, audioBytes []byte) ScoreResponse {
	// TODO: 换真 Key — send audioBytes + wordText to Xunfei ISE when keys are provisioned.
	return p.fallback.Score(ctx, wordText, audioBytes)
}

type Service struct {
	xunfeiAppID     string
	xunfeiAPIKey    string
	xunfeiAPISecret string
	provider        PronunciationProvider
}

func NewService() *Service {
	s := &Service{
		xunfeiAppID:     os.Getenv("XUNFEI_APP_ID"),
		xunfeiAPIKey:    os.Getenv("XUNFEI_API_KEY"),
		xunfeiAPISecret: os.Getenv("XUNFEI_API_SECRET"),
	}
	if s.HasXunfeiKeys() {
		s.provider = &XunfeiISEProvider{
			appID:     s.xunfeiAppID,
			apiKey:    s.xunfeiAPIKey,
			apiSecret: s.xunfeiAPISecret,
		}
	} else {
		s.provider = &MockProvider{}
	}
	return s
}

func (s *Service) HasXunfeiKeys() bool {
	return strings.TrimSpace(s.xunfeiAppID) != "" &&
		strings.TrimSpace(s.xunfeiAPIKey) != "" &&
		strings.TrimSpace(s.xunfeiAPISecret) != ""
}

func (s *Service) Score(ctx context.Context, wordText string, audioBytes []byte) ScoreResponse {
	return s.provider.Score(ctx, wordText, audioBytes)
}

// DecodeBase64Audio decodes base64 audio payload, tolerating optional data URL prefix.
func DecodeBase64Audio(raw string) []byte {
	trimmed := strings.TrimSpace(raw)
	if trimmed == "" {
		return nil
	}
	if idx := strings.Index(trimmed, ","); idx != -1 && strings.Contains(trimmed[:idx], "base64") {
		trimmed = trimmed[idx+1:]
	}
	decoded, err := base64.StdEncoding.DecodeString(trimmed)
	if err != nil {
		return []byte(trimmed)
	}
	return decoded
}
