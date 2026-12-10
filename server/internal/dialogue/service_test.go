package dialogue

import (
	"context"
	"strings"
	"testing"
)

func TestDialogueKnowledgeBaseAndToneDifference(t *testing.T) {
	svc, err := NewService()
	if err != nil {
		t.Fatalf("NewService() error: %v", err)
	}

	miloResp := svc.Reply(context.Background(), ChatRequest{
		LessonID:    "L1_02",
		CharacterID: "milo",
		Text:        "What is sun?",
	})
	lunaResp := svc.Reply(context.Background(), ChatRequest{
		LessonID:    "L1_02",
		CharacterID: "luna",
		Text:        "What is sun?",
	})

	if !strings.Contains(miloResp.AIText, "Roar!") || !strings.Contains(miloResp.AIText, "太阳") {
		t.Fatalf("unexpected milo reply: %q", miloResp.AIText)
	}
	if !strings.Contains(lunaResp.AIText, "Meow~") || !strings.Contains(lunaResp.AIText, "太阳") {
		t.Fatalf("unexpected luna reply: %q", lunaResp.AIText)
	}
	if miloResp.AIText == lunaResp.AIText {
		t.Fatal("expected Milo and Luna tones to differ")
	}

	// Verify repeated identical question rotates through multiple variants
	miloResp2 := svc.Reply(context.Background(), ChatRequest{
		LessonID:    "L1_02",
		CharacterID: "milo",
		Text:        "What is sun?",
	})
	if miloResp2.AIText == miloResp.AIText {
		t.Fatalf("expected rotating variant on repeated question, got identical %q", miloResp2.AIText)
	}
}

func TestDialogueGuardrailPullsBackOffTopic(t *testing.T) {
	svc, err := NewService()
	if err != nil {
		t.Fatalf("NewService() error: %v", err)
	}

	resp := svc.Reply(context.Background(), ChatRequest{
		LessonID:    "L1_02",
		CharacterID: "luna",
		Text:        "Tell me about bitcoin stocks and politics",
	})
	if !strings.Contains(resp.AIText, "outside our class") || !strings.Contains(resp.AIText, "sun") {
		t.Fatalf("expected guardrail pull-back to sun, got: %q", resp.AIText)
	}
}
