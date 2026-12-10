package course

import (
	"encoding/json"
	"fmt"
	"strings"
)

var validStepTypes = map[string]bool{
	"warmup_video":        true,
	"story_video_overlay": true,
	"vocab_drill":         true,
	"ai_dialogue_slot":    true,
	"wrap_up_game":        true,
}

var videoRequiredStepTypes = map[string]bool{
	"warmup_video":        true,
	"story_video_overlay": true,
}

// ValidateLessonSchema parses and validates a raw LessonSchemaV1 JSON payload.
func ValidateLessonSchema(rawJSON []byte) error {
	var schema LessonSchemaV1
	if err := json.Unmarshal(rawJSON, &schema); err != nil {
		return fmt.Errorf("invalid json: %w", err)
	}
	return ValidateLessonStruct(schema)
}

// ValidateLessonStruct enforces all Schema V1 structural and referential rules.
func ValidateLessonStruct(s LessonSchemaV1) error {
	if s.SchemaVersion != "1.0" {
		return fmt.Errorf("schema_version must be '1.0', got %q", s.SchemaVersion)
	}
	if strings.TrimSpace(s.ID) == "" {
		return fmt.Errorf("id must not be empty")
	}
	if s.Level != "L1" && s.Level != "L2" {
		return fmt.Errorf("level must be 'L1' or 'L2', got %q", s.Level)
	}
	if strings.TrimSpace(s.Title) == "" {
		return fmt.Errorf("title must not be empty")
	}
	if s.LessonType != "standard_25m" && s.LessonType != "micro_10m" {
		return fmt.Errorf("lesson_type must be 'standard_25m' or 'micro_10m', got %q", s.LessonType)
	}
	if s.Duration <= 0 {
		return fmt.Errorf("duration must be > 0, got %d", s.Duration)
	}
	if s.CharacterDefault != "milo" && s.CharacterDefault != "luna" {
		return fmt.Errorf("character_default must be 'milo' or 'luna', got %q", s.CharacterDefault)
	}
	if len(s.Steps) == 0 {
		return fmt.Errorf("steps must not be empty")
	}
	if s.LessonType == "standard_25m" && len(s.Steps) != 5 {
		return fmt.Errorf("standard_25m must have exactly 5 steps, got %d", len(s.Steps))
	}

	knowledgeIDs := make(map[string]bool)
	for _, v := range s.VocabList {
		if strings.TrimSpace(v.VocabID) == "" || strings.TrimSpace(v.Word) == "" {
			return fmt.Errorf("vocab_list item must have non-empty vocab_id and word")
		}
		knowledgeIDs[v.VocabID] = true
	}
	for _, g := range s.GrammarPoints {
		if strings.TrimSpace(g.GrammarID) == "" || strings.TrimSpace(g.Pattern) == "" {
			return fmt.Errorf("grammar_points item must have non-empty grammar_id and pattern")
		}
		knowledgeIDs[g.GrammarID] = true
	}

	seenInteractionIDs := make(map[string]bool)
	for idx, step := range s.Steps {
		expectedIndex := idx + 1
		if step.StepIndex != expectedIndex {
			return fmt.Errorf("step[%d].step_index must be %d (continuous), got %d", idx, expectedIndex, step.StepIndex)
		}
		if strings.TrimSpace(step.StepID) == "" {
			return fmt.Errorf("step[%d].step_id must not be empty", idx)
		}
		if strings.TrimSpace(step.Title) == "" {
			return fmt.Errorf("step[%d].title must not be empty", idx)
		}
		if !validStepTypes[step.Type] {
			return fmt.Errorf("step[%d].type %q is invalid", idx, step.Type)
		}
		if step.Duration <= 0 {
			return fmt.Errorf("step[%d].duration must be > 0", idx)
		}
		if videoRequiredStepTypes[step.Type] && strings.TrimSpace(step.ResourceURL) == "" {
			return fmt.Errorf("step[%d].resource_url must not be empty for video step type %q", idx, step.Type)
		}
		for _, spd := range step.AllowSpeed {
			if spd <= 0 || spd > 2.0 {
				return fmt.Errorf("step[%d].allow_speed %.2f must be in (0, 2.0]", idx, spd)
			}
		}

		for j, inter := range step.Interactions {
			if strings.TrimSpace(inter.InteractionID) == "" {
				return fmt.Errorf("step[%d].interactions[%d].interaction_id must not be empty", idx, j)
			}
			if seenInteractionIDs[inter.InteractionID] {
				return fmt.Errorf("duplicate interaction_id %q", inter.InteractionID)
			}
			seenInteractionIDs[inter.InteractionID] = true

			if inter.TriggerAtSec <= 0 || inter.TriggerAtSec >= step.Duration {
				return fmt.Errorf("interaction %q trigger_at_sec (%d) must be > 0 and < step.duration (%d)", inter.InteractionID, inter.TriggerAtSec, step.Duration)
			}
			if strings.TrimSpace(inter.KnowledgeID) == "" || !knowledgeIDs[inter.KnowledgeID] {
				return fmt.Errorf("interaction %q references unknown knowledge_id %q", inter.InteractionID, inter.KnowledgeID)
			}

			switch inter.OverlayType {
			case "quiz_choice":
				if strings.TrimSpace(inter.QuestionText) == "" {
					return fmt.Errorf("interaction %q quiz_choice requires question_text", inter.InteractionID)
				}
				if err := validateChoiceOptions(inter.InteractionID, "quiz_choice", inter.Options); err != nil {
					return err
				}
			case "follow_read":
				if strings.TrimSpace(inter.TargetText) == "" {
					return fmt.Errorf("interaction %q follow_read requires target_text", inter.InteractionID)
				}
				if inter.FallbackChoice == nil {
					return fmt.Errorf("interaction %q follow_read requires fallback_choice", inter.InteractionID)
				}
				if err := validateChoiceOptions(inter.InteractionID, "fallback_choice", inter.FallbackChoice.Options); err != nil {
					return err
				}
			default:
				return fmt.Errorf("interaction %q has unsupported overlay_type %q", inter.InteractionID, inter.OverlayType)
			}
		}
	}

	return nil
}

func validateChoiceOptions(interactionID, kind string, options []ChoiceOption) error {
	if len(options) < 2 {
		return fmt.Errorf("interaction %q %s must have at least 2 options, got %d", interactionID, kind, len(options))
	}
	correctCount := 0
	for _, opt := range options {
		if strings.TrimSpace(opt.ID) == "" || strings.TrimSpace(opt.Label) == "" {
			return fmt.Errorf("interaction %q %s option must have non-empty id and label", interactionID, kind)
		}
		if opt.IsCorrect {
			correctCount++
		}
	}
	if correctCount != 1 {
		return fmt.Errorf("interaction %q %s must have exactly 1 option with is_correct=true, got %d", interactionID, kind, correctCount)
	}
	return nil
}
