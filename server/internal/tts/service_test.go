package tts

import (
	"context"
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
