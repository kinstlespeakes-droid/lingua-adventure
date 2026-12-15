package tts

import (
	"context"
	"os"
	"path/filepath"
	"strings"
	"testing"
)

func TestSynthesizeCharacterVoiceSeparation(t *testing.T) {
	svc := NewService("http://localhost:8080")

	lunaResp := svc.Synthesize(context.Background(), SpeakRequest{
		CharacterID: "luna",
		Text:        "sun",
	})
	if lunaResp.VoiceID != LunaVoiceID || lunaResp.Gender != "female" || lunaResp.Rate != 0.9 {
		t.Fatalf("unexpected luna TTS metadata: %+v", lunaResp)
	}
	if !strings.HasSuffix(lunaResp.AudioURL, "/static/audio/luna/sun.wav") {
		t.Fatalf("unexpected luna audio url: %s", lunaResp.AudioURL)
	}

	miloResp := svc.Synthesize(context.Background(), SpeakRequest{
		CharacterID: "milo",
		Text:        "sun",
	})
	if miloResp.VoiceID != MiloVoiceID || miloResp.Gender != "male" || miloResp.Rate != 1.0 {
		t.Fatalf("unexpected milo TTS metadata: %+v", miloResp)
	}
	if !strings.HasSuffix(miloResp.AudioURL, "/static/audio/milo/sun.wav") {
		t.Fatalf("unexpected milo audio url: %s", miloResp.AudioURL)
	}
}

func TestSynthesizeCachesSentenceWav(t *testing.T) {
	tmp := t.TempDir()
	svc := &Service{
		baseURL:   "http://localhost:8080",
		staticDir: tmp,
	}
	resp := svc.Synthesize(context.Background(), SpeakRequest{
		CharacterID: "luna",
		Text:        "Hello, hello, I am Milo!",
	})
	if !resp.Cached || !strings.Contains(resp.AudioURL, "/static/audio/cache/luna/") {
		t.Fatalf("expected cached luna sentence url, got %+v", resp)
	}
	rel := strings.TrimPrefix(resp.AudioURL, "http://localhost:8080/static/")
	data, err := os.ReadFile(filepath.Join(tmp, filepath.FromSlash(rel)))
	if err != nil || len(data) < 44 || string(data[:4]) != "RIFF" {
		t.Fatalf("expected valid RIFF wav file on disk, err=%v len=%d", err, len(data))
	}
}
