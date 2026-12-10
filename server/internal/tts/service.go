package tts

import (
	"context"
	"os"
	"strings"
)

const (
	LunaVoiceID = "zh-CN-XiaoxiaoNeural"
	MiloVoiceID = "en-US-GuyNeural"
)

type SpeakRequest struct {
	CharacterID string `json:"character_id"`
	Text        string `json:"text" binding:"required"`
}

type SpeakResponse struct {
	AudioURL string  `json:"audio_url"`
	VoiceID  string  `json:"voice_id"`
	Gender   string  `json:"gender"`
	Rate     float64 `json:"rate"`
}

type Service struct {
	ttsAPIKey string
	baseURL   string
}

func NewService(baseURL string) *Service {
	if strings.TrimSpace(baseURL) == "" {
		baseURL = "http://localhost:8080"
	}
	return &Service{
		ttsAPIKey: os.Getenv("TTS_API_KEY"),
		baseURL:   strings.TrimRight(baseURL, "/"),
	}
}

// Synthesize resolves character-locked voice_id and returns pre-recorded female/male audio URL when no cloud TTS key is set.
func (s *Service) Synthesize(_ context.Context, req SpeakRequest) SpeakResponse {
	// TODO: 换真 Key (call Azure/Xunfei TTS with s.ttsAPIKey when configured)
	_ = s.ttsAPIKey

	charID := strings.ToLower(strings.TrimSpace(req.CharacterID))
	if charID != "luna" {
		charID = "milo"
	}

	voiceID := MiloVoiceID
	gender := "male"
	rate := 1.0
	if charID == "luna" {
		voiceID = LunaVoiceID
		gender = "female"
		rate = 0.9
	}

	lower := strings.ToLower(strings.TrimSpace(req.Text))
	cleanWord := strings.Trim(lower, ".,!?;:\"' ")
	var filename string
	switch cleanWord {
	case "sun", "morning", "milk", "brush",
		"cow", "pig", "duck", "sheep",
		"red", "blue", "yellow", "green",
		"one", "two", "three", "four",
		"mom", "dad", "sister", "brother",
		"apple", "banana", "grape", "orange",
		"book", "pen", "desk", "bag",
		"sunny", "rainy", "windy", "cloudy",
		"ball", "car", "doll", "kite",
		"eye", "ear", "nose", "hand",
		"moon", "star", "bed", "sleep":
		filename = cleanWord + ".wav"
	default:
		switch {
		case strings.Contains(lower, "sun") || strings.Contains(lower, "太阳"):
			filename = "reply_sun.wav"
		case strings.Contains(lower, "morning") || strings.Contains(lower, "早上"):
			filename = "reply_morning.wav"
		case strings.Contains(lower, "milk") || strings.Contains(lower, "牛奶"):
			filename = "reply_milk.wav"
		case strings.Contains(lower, "brush") || strings.Contains(lower, "刷牙"):
			filename = "reply_brush.wav"
		default:
			filename = "reply_default.wav"
		}
	}

	return SpeakResponse{
		AudioURL: s.baseURL + "/static/audio/" + charID + "/" + filename,
		VoiceID:  voiceID,
		Gender:   gender,
		Rate:     rate,
	}
}
