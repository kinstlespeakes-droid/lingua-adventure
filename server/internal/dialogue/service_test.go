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

	// Verify Chinese off-topic game question also triggers guardrail and pulls back to current lesson word
	respGame := svc.Reply(context.Background(), ChatRequest{
		LessonID:    "L1_02",
		CharacterID: "luna",
		Text:        "你最喜欢玩什么游戏？",
	})
	if !strings.Contains(respGame.AIText, "outside our class") || !strings.Contains(respGame.AIText, "sun") {
		t.Fatalf("expected game off-topic pull-back to sun, got: %q", respGame.AIText)
	}

	respL107 := svc.Reply(context.Background(), ChatRequest{
		LessonID:    "L1_07",
		CharacterID: "milo",
		Text:        "你最喜欢玩什么游戏？",
	})
	if !strings.Contains(respL107.AIText, "outside our class") || !strings.Contains(respL107.AIText, "apple") {
		t.Fatalf("expected L1_07 off-topic pull-back to apple, got: %q", respL107.AIText)
	}
}

func TestDialogueSprint3LessonsAndVariants(t *testing.T) {
	svc, err := NewService()
	if err != nil {
		t.Fatalf("NewService() error: %v", err)
	}

	r1 := svc.Reply(context.Background(), ChatRequest{
		LessonID:    "L1_03",
		CharacterID: "milo",
		Text:        "What is cow?",
	})
	r2 := svc.Reply(context.Background(), ChatRequest{
		LessonID:    "L1_03",
		CharacterID: "luna",
		Text:        "What is cow?",
	})
	if !strings.Contains(r1.AIText, "Roar!") || (!strings.Contains(r1.AIText, "cow") && !strings.Contains(r1.AIText, "奶牛")) {
		t.Fatalf("expected milo cow reply, got %q", r1.AIText)
	}
	if !strings.Contains(r2.AIText, "Meow~") || (!strings.Contains(r2.AIText, "cow") && !strings.Contains(r2.AIText, "奶牛")) {
		t.Fatalf("expected luna cow reply, got %q", r2.AIText)
	}

	rApple := svc.Reply(context.Background(), ChatRequest{
		LessonID:    "L1_07",
		CharacterID: "luna",
		Text:        "apple",
	})
	if !strings.Contains(rApple.AIText, "Meow~") || (!strings.Contains(rApple.AIText, "apple") && !strings.Contains(rApple.AIText, "苹果")) {
		t.Fatalf("expected luna apple reply, got %q", rApple.AIText)
	}
}

func TestSprint4SixCharactersAndPerWordRotation(t *testing.T) {
	svc, err := NewService()
	if err != nil {
		t.Fatalf("NewService() error: %v", err)
	}

	checks := []struct {
		charID string
		prefix string
	}{
		{"bruno", "Bruno"},
		{"ollie", "Ollie"},
		{"ruby", "Ruby"},
		{"mia", "Mia"},
	}
	for _, c := range checks {
		r1 := svc.Reply(context.Background(), ChatRequest{
			LessonID:    "L1_02",
			CharacterID: c.charID,
			Text:        "What is sun?",
		})
		r2 := svc.Reply(context.Background(), ChatRequest{
			LessonID:    "L1_02",
			CharacterID: c.charID,
			Text:        "What is sun?",
		})
		if !strings.Contains(r1.AIText, c.prefix) {
			t.Fatalf("%s reply missing prefix %q: %q", c.charID, c.prefix, r1.AIText)
		}
		if r1.AIText == r2.AIText {
			t.Fatalf("%s consecutive identical word question repeated: %q", c.charID, r1.AIText)
		}
	}
}

func TestSprint6ModerationAnd96Words(t *testing.T) {
	svc, err := NewService()
	if err != nil {
		t.Fatalf("NewService() error: %v", err)
	}

	evasions := []string{"se qing", "k1ll", "g.u.n", "baoli", "手机号是多少", "m1necraft"}
	for _, ev := range evasions {
		r := svc.ReplyForUser(context.Background(), 99, ChatRequest{
			LessonID:    "L1_02",
			CharacterID: "milo",
			Text:        ev,
		})
		if !strings.Contains(r.AIText, "outside our class") {
			t.Fatalf("expected guardrail pullback for %q, got %q", ev, r.AIText)
		}
	}

	logs := svc.GetLogs(99)
	if len(logs) != len(evasions) {
		t.Fatalf("expected %d blocked logs, got %d", len(evasions), len(logs))
	}

	// Extension word & pattern lookup
	extResp := svc.Reply(context.Background(), ChatRequest{
		LessonID:    "L1_03",
		CharacterID: "luna",
		Text:        "What is horse?",
	})
	if !strings.Contains(extResp.AIText, "Meow~") || !strings.Contains(extResp.AIText, "horse") {
		t.Fatalf("expected extension word horse reply, got %q", extResp.AIText)
	}
}
