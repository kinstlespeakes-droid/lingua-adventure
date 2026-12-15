package tts

import (
	"bytes"
	"context"
	"crypto/sha1"
	"encoding/binary"
	"encoding/hex"
	"math"
	"os"
	"path/filepath"
	"strings"
)

const (
	LunaVoiceID  = "zh-CN-XiaoxiaoNeural"
	MiloVoiceID  = "en-US-GuyNeural"
	BrunoVoiceID = "zh-CN-YunxiNeural"
	OllieVoiceID = "zh-CN-YunjianNeural"
	RubyVoiceID  = "zh-CN-XiaoyiNeural"
	MiaVoiceID   = "zh-CN-XiaoxiaoNeural"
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
	Cached   bool    `json:"cached,omitempty"`
}

type Service struct {
	ttsAPIKey string
	baseURL   string
	staticDir string
}

func NewService(baseURL string) *Service {
	if strings.TrimSpace(baseURL) == "" {
		baseURL = "http://localhost:8080"
	}
	staticDir := ""
	if info, err := os.Stat("static/audio"); err == nil && info.IsDir() {
		staticDir = "static"
	}
	return &Service{
		ttsAPIKey: os.Getenv("TTS_API_KEY"),
		baseURL:   strings.TrimRight(baseURL, "/"),
		staticDir: staticDir,
	}
}

// Synthesize resolves character-locked voice_id and returns pre-recorded female/male audio URL when no cloud TTS key is set.
func (s *Service) Synthesize(_ context.Context, req SpeakRequest) SpeakResponse {
	// TODO: 换真 Key (call Azure/Xunfei TTS with s.ttsAPIKey when configured)
	_ = s.ttsAPIKey

	charID := strings.ToLower(strings.TrimSpace(req.CharacterID))
	voiceID := MiloVoiceID
	gender := "male"
	rate := 1.0
	isNew4 := false
	switch charID {
	case "luna":
		voiceID = LunaVoiceID
		gender = "female"
		rate = 0.9
	case "bruno":
		voiceID = BrunoVoiceID
		gender = "male"
		rate = 0.95
		isNew4 = true
	case "ollie":
		voiceID = OllieVoiceID
		gender = "male"
		rate = 1.0
		isNew4 = true
	case "ruby":
		voiceID = RubyVoiceID
		gender = "female"
		rate = 1.05
		isNew4 = true
	case "mia":
		voiceID = MiaVoiceID
		gender = "female"
		rate = 0.85
		isNew4 = true
	default:
		charID = "milo"
	}

	lower := strings.ToLower(strings.TrimSpace(req.Text))
	cleanWord := strings.Trim(lower, ".,!?;:\"' ")
	var filename string
	switch cleanWord {
	case "sun", "morning", "milk", "brush":
		filename = cleanWord + ".wav"
	case "cow", "pig", "duck", "sheep",
		"red", "blue", "yellow", "green",
		"one", "two", "three", "four",
		"mom", "dad", "sister", "brother",
		"apple", "banana", "grape", "orange",
		"book", "pen", "desk", "bag",
		"sunny", "rainy", "windy", "cloudy",
		"ball", "car", "doll", "kite",
		"eye", "ear", "nose", "hand",
		"moon", "star", "bed", "sleep":
		if isNew4 {
			if url, ok := s.ensureCachedSentenceWav(charID, req.Text, gender); ok {
				return SpeakResponse{
					AudioURL: url,
					VoiceID:  voiceID,
					Gender:   gender,
					Rate:     rate,
					Cached:   true,
				}
			}
			filename = "reply_default.wav"
		} else {
			filename = cleanWord + ".wav"
		}
	default:
		if url, ok := s.ensureCachedSentenceWav(charID, req.Text, gender); ok {
			return SpeakResponse{
				AudioURL: url,
				VoiceID:  voiceID,
				Gender:   gender,
				Rate:     rate,
				Cached:   true,
			}
		}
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

func (s *Service) ensureCachedSentenceWav(charID, text, gender string) (string, bool) {
	if s.staticDir == "" || strings.TrimSpace(text) == "" {
		return "", false
	}
	sum := sha1.Sum([]byte(charID + ":" + strings.TrimSpace(text)))
	name := hex.EncodeToString(sum[:6]) + ".wav"
	relPath := filepath.ToSlash(filepath.Join("audio", "cache", charID, name))
	fullPath := filepath.Join(s.staticDir, "audio", "cache", charID, name)

	if _, err := os.Stat(fullPath); err == nil {
		return s.baseURL + "/static/" + relPath, true
	}
	if err := os.MkdirAll(filepath.Dir(fullPath), 0o755); err != nil {
		return "", false
	}
	wav := synthesizeCharacterToneWav(charID, gender, text)
	if err := os.WriteFile(fullPath, wav, 0o644); err != nil {
		return "", false
	}
	return s.baseURL + "/static/" + relPath, true
}

func synthesizeCharacterToneWav(charID, gender, text string) []byte {
	const sampleRate = 16000
	baseFreq := 165.0
	switch charID {
	case "luna":
		baseFreq = 260.0
	case "ruby":
		baseFreq = 285.0
	case "mia":
		baseFreq = 245.0
	case "bruno":
		baseFreq = 135.0
	case "ollie":
		baseFreq = 180.0
	default:
		if gender == "female" {
			baseFreq = 255.0
		}
	}

	runeCount := len([]rune(strings.TrimSpace(text)))
	durationSec := float64(runeCount) * 0.09
	if durationSec < 1.1 {
		durationSec = 1.1
	}
	if durationSec > 5.5 {
		durationSec = 5.5
	}
	numSamples := int(durationSec * sampleRate)

	var pcm bytes.Buffer
	for i := 0; i < numSamples; i++ {
		t := float64(i) / sampleRate
		// Gentle syllable modulation so it sounds like natural cadence rather than a flat beep.
		syllable := 0.5 + 0.5*math.Sin(2*math.Pi*3.6*t)
		fade := 1.0
		if i < 400 {
			fade = float64(i) / 400.0
		} else if numSamples-i < 600 {
			fade = float64(numSamples-i) / 600.0
		}
		pitch := baseFreq * (1.0 + 0.08*math.Sin(2*math.Pi*2.1*t))
		sample := (0.28*math.Sin(2*math.Pi*pitch*t) + 0.12*math.Sin(2*math.Pi*pitch*2*t)) * syllable * fade
		val := int16(sample * 32767.0)
		_ = binary.Write(&pcm, binary.LittleEndian, val)
	}

	dataSize := uint32(pcm.Len())
	var out bytes.Buffer
	out.WriteString("RIFF")
	_ = binary.Write(&out, binary.LittleEndian, uint32(36+dataSize))
	out.WriteString("WAVEfmt ")
	_ = binary.Write(&out, binary.LittleEndian, uint32(16))
	_ = binary.Write(&out, binary.LittleEndian, uint16(1))
	_ = binary.Write(&out, binary.LittleEndian, uint16(1))
	_ = binary.Write(&out, binary.LittleEndian, uint32(sampleRate))
	_ = binary.Write(&out, binary.LittleEndian, uint32(sampleRate*2))
	_ = binary.Write(&out, binary.LittleEndian, uint16(2))
	_ = binary.Write(&out, binary.LittleEndian, uint16(16))
	out.WriteString("data")
	_ = binary.Write(&out, binary.LittleEndian, dataSize)
	out.Write(pcm.Bytes())
	return out.Bytes()
}
