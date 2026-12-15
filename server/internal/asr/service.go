package asr

import (
	"context"
	"encoding/base64"
	"os"
	"strings"
)

type RecognizeRequest struct {
	Audio       string   `json:"audio"`
	LessonID    string   `json:"lesson_id"`
	Language    string   `json:"language"`
	HintPhrases []string `json:"hint_phrases"`
}

type RecognizeResponse struct {
	Text       string  `json:"text"`
	Confidence float64 `json:"confidence"`
	Provider   string  `json:"provider"`
	Reason     string  `json:"reason,omitempty"`
}

type Service struct {
	appID  string
	apiKey string
}

func NewService() *Service {
	return &Service{
		appID:  os.Getenv("XUNFEI_ASR_APP_ID"),
		apiKey: os.Getenv("XUNFEI_ASR_API_KEY"),
	}
}

// Recognize transcribes child speech. Web clients run browser SpeechRecognition first
// and fall back to this endpoint; when cloud ASR keys are absent it uses a deterministic mock.
func (s *Service) Recognize(_ context.Context, req RecognizeRequest, rawAudio []byte) RecognizeResponse {
	// TODO: 换真 Key (integrate Xunfei IAT/ASR API when XUNFEI_ASR_APP_ID & XUNFEI_ASR_API_KEY are set)
	_ = s.appID
	_ = s.apiKey

	audioBytes := rawAudio
	if len(audioBytes) == 0 && strings.TrimSpace(req.Audio) != "" {
		decoded, err := base64.StdEncoding.DecodeString(strings.TrimSpace(req.Audio))
		if err == nil {
			audioBytes = decoded
		} else {
			audioBytes = []byte(req.Audio)
		}
	}

	if len(audioBytes) < 128 {
		return RecognizeResponse{
			Text:       "",
			Confidence: 0,
			Provider:   "mock",
			Reason:     "empty_or_too_short",
		}
	}

	// Pick deterministically from hint_phrases if provided so in-lesson prompts match cleanly.
	if len(req.HintPhrases) > 0 {
		idx := len(audioBytes) % len(req.HintPhrases)
		phrase := strings.TrimSpace(req.HintPhrases[idx])
		if phrase != "" {
			return RecognizeResponse{
				Text:       phrase,
				Confidence: 0.88,
				Provider:   "mock",
			}
		}
	}

	return RecognizeResponse{
		Text:       "What is sun?",
		Confidence: 0.85,
		Provider:   "mock",
	}
}
