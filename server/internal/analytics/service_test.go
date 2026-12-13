package analytics

import (
	"testing"
	"time"
)

func TestAnalyticsSanitizeAndCost(t *testing.T) {
	svc := NewService()
	svc.RecordEvent(7, Event{
		EventName: "lesson_complete",
		LessonID:  "L1_03",
		Props: map[string]string{
			"raw_audio": "secret",
			"phone":     "13800138000",
			"age_group": "6-8",
		},
	})
	svc.RecordAICall(7, "tts")
	svc.RecordAICall(7, "pronunciation")
	svc.RecordAICall(7, "llm")
	svc.RecordRequestTelemetry(600*time.Millisecond, 500)

	cs, evCount, slow, errs := svc.GetUserReport(7)
	if evCount != 1 || cs.TTSCalls != 1 || cs.PronunciationCalls != 1 || cs.LLMCalls != 1 {
		t.Fatalf("unexpected stats: cs=%+v evCount=%d", cs, evCount)
	}
	if slow != 1 || errs != 1 {
		t.Fatalf("expected slow=1 errs=1, got %d %d", slow, errs)
	}
	if _, hasAudio := svc.events[0].Props["raw_audio"]; hasAudio {
		t.Fatalf("expected raw_audio stripped from props")
	}
	if _, hasPhone := svc.events[0].Props["phone"]; hasPhone {
		t.Fatalf("expected phone stripped from props")
	}

	svc.ClearUser(7)
	cs2, evCount2, _, _ := svc.GetUserReport(7)
	if evCount2 != 0 || cs2.TTSCalls != 0 {
		t.Fatalf("expected cleared user data, got ev=%d cs=%+v", evCount2, cs2)
	}
}
