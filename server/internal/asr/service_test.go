package asr

import (
	"context"
	"encoding/base64"
	"strings"
	"testing"
)

func TestRecognizeEmptyReturnsEmptyText(t *testing.T) {
	svc := NewService()
	resp := svc.Recognize(context.Background(), RecognizeRequest{
		LessonID: "L1_01",
		Audio:    "",
	}, nil)
	if resp.Text != "" || resp.Confidence != 0 || resp.Reason != "empty_or_too_short" {
		t.Fatalf("expected empty response for empty audio, got %+v", resp)
	}
}

func TestRecognizeWithValidAudioUsesHintOrDefault(t *testing.T) {
	svc := NewService()
	payload := base64.StdEncoding.EncodeToString([]byte(strings.Repeat("a", 512)))
	resp := svc.Recognize(context.Background(), RecognizeRequest{
		LessonID:    "L1_01",
		Audio:       payload,
		HintPhrases: []string{"Hello, Milo!"},
	}, nil)
	if resp.Text != "Hello, Milo!" || resp.Confidence <= 0 || resp.Provider != "mock" {
		t.Fatalf("unexpected ASR response: %+v", resp)
	}
}
