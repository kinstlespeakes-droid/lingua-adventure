package course

import (
	"encoding/json"
	"strings"
	"testing"
)

func validStandardLesson() LessonSchemaV1 {
	return LessonSchemaV1{
		SchemaVersion:    "1.0",
		ID:               "L1_TEST",
		Level:            "L1",
		Title:            "Test Lesson",
		LessonType:       "standard_25m",
		Duration:         1500,
		CharacterDefault: "milo",
		BGM: BGMConfig{
			URL:           "https://example.com/bgm.mp3",
			NormalVolume:  0.3,
			DuckingVolume: 0.1,
		},
		VocabList: []VocabItem{
			{VocabID: "V_HELLO", Word: "hello", Phonetic: "/həˈləʊ/", MeaningZH: "你好"},
		},
		GrammarPoints: []GrammarPoint{
			{GrammarID: "G_GREET", Pattern: "Hello, I am ...", Example: "Hello, I am Milo!"},
		},
		Steps: []LessonStep{
			{StepIndex: 1, StepID: "S1", Type: "warmup_video", Title: "Warm Up", Duration: 120, ResourceURL: "https://example.com/1.m3u8", AllowSpeed: []float64{0.75, 1.0, 1.25}},
			{
				StepIndex: 2, StepID: "S2", Type: "story_video_overlay", Title: "Story", Duration: 300, ResourceURL: "https://example.com/2.m3u8",
				Interactions: []StepInteraction{
					{
						InteractionID: "I1", TriggerAtSec: 5, PauseVideo: true, OverlayType: "quiz_choice", StayTimeoutSec: 15, KnowledgeID: "V_HELLO",
						QuestionText: "Which one is hello?",
						Options: []ChoiceOption{
							{ID: "A", Label: "Hello", IsCorrect: true},
							{ID: "B", Label: "Bye", IsCorrect: false},
						},
					},
					{
						InteractionID: "I2", TriggerAtSec: 12, PauseVideo: true, OverlayType: "follow_read", StayTimeoutSec: 20, KnowledgeID: "G_GREET",
						TargetText: "Hello, I am Milo!", PassScore: 60, StarScore: 85, MaxASRFailBeforeFallback: 2,
						FallbackChoice: &QuizChoicePayload{
							QuestionText: "Pick the greeting",
							Options: []ChoiceOption{
								{ID: "A", Label: "Hello, I am Milo!", IsCorrect: true},
								{ID: "B", Label: "Good night", IsCorrect: false},
							},
						},
					},
				},
			},
			{StepIndex: 3, StepID: "S3", Type: "vocab_drill", Title: "Words", Duration: 300, ResourceURL: "https://example.com/3.m3u8"},
			{StepIndex: 4, StepID: "S4", Type: "ai_dialogue_slot", Title: "Talk", Duration: 300},
			{StepIndex: 5, StepID: "S5", Type: "wrap_up_game", Title: "Game", Duration: 480},
		},
	}
}

func TestValidateLessonSchema_Valid(t *testing.T) {
	raw, err := json.Marshal(validStandardLesson())
	if err != nil {
		t.Fatalf("marshal: %v", err)
	}
	if err := ValidateLessonSchema(raw); err != nil {
		t.Fatalf("expected valid lesson schema, got error: %v", err)
	}
}

func TestValidateLessonSchema_RejectsInvalidCases(t *testing.T) {
	tests := []struct {
		name    string
		mutate  func(*LessonSchemaV1)
		wantErr string
	}{
		{
			name: "standard_25m missing 5th step",
			mutate: func(s *LessonSchemaV1) {
				s.Steps = s.Steps[:4]
			},
			wantErr: "must have exactly 5 steps",
		},
		{
			name: "non-continuous step_index",
			mutate: func(s *LessonSchemaV1) {
				s.Steps[2].StepIndex = 99
			},
			wantErr: "continuous",
		},
		{
			name: "trigger_at_sec out of range",
			mutate: func(s *LessonSchemaV1) {
				s.Steps[1].Interactions[0].TriggerAtSec = 300
			},
			wantErr: "trigger_at_sec",
		},
		{
			name: "unknown knowledge_id",
			mutate: func(s *LessonSchemaV1) {
				s.Steps[1].Interactions[0].KnowledgeID = "V_UNKNOWN"
			},
			wantErr: "unknown knowledge_id",
		},
		{
			name: "quiz_choice has two correct options",
			mutate: func(s *LessonSchemaV1) {
				s.Steps[1].Interactions[0].Options[1].IsCorrect = true
			},
			wantErr: "exactly 1 option",
		},
		{
			name: "fallback_choice has only 1 option",
			mutate: func(s *LessonSchemaV1) {
				s.Steps[1].Interactions[1].FallbackChoice.Options = s.Steps[1].Interactions[1].FallbackChoice.Options[:1]
			},
			wantErr: "at least 2 options",
		},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			s := validStandardLesson()
			tc.mutate(&s)
			raw, _ := json.Marshal(s)
			err := ValidateLessonSchema(raw)
			if err == nil {
				t.Fatalf("expected error containing %q, got nil", tc.wantErr)
			}
			if !strings.Contains(err.Error(), tc.wantErr) {
				t.Fatalf("expected error containing %q, got %v", tc.wantErr, err)
			}
		})
	}
}
