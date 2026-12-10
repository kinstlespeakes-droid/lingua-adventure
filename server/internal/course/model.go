package course

import "time"

// Lesson maps to the `lessons` table in PostgreSQL.
type Lesson struct {
	ID        string `gorm:"primaryKey;size:32" json:"id"`
	Level     string `gorm:"size:16;index;not null" json:"level"`
	Title     string `gorm:"size:128;not null" json:"title"`
	Duration  int    `gorm:"not null" json:"duration"`
	VideoURL  string `gorm:"size:512;not null" json:"video_url"`
	StepsJSON string `gorm:"type:text;not null" json:"steps_json"`
}

func (Lesson) TableName() string {
	return "lessons"
}

// LessonProgress maps to `lesson_progress` table in PostgreSQL.
type LessonProgress struct {
	ID                    uint64    `gorm:"primaryKey;autoIncrement" json:"-"`
	UserID                uint64    `gorm:"uniqueIndex:idx_user_lesson;not null" json:"user_id"`
	LessonID              string    `gorm:"size:32;uniqueIndex:idx_user_lesson;not null" json:"lesson_id"`
	CurrentStep           int       `gorm:"not null;default:1" json:"current_step"`
	PlaySeconds           int       `gorm:"not null;default:0" json:"play_seconds"`
	CompletedInteractions string    `gorm:"type:text;not null;default:'[]'" json:"-"`
	Status                string    `gorm:"size:24;not null;default:'in_progress'" json:"status"`
	UpdatedAt             time.Time `gorm:"autoUpdateTime" json:"updated_at"`
}

func (LessonProgress) TableName() string {
	return "lesson_progress"
}

// ProgressPayload is the snake_case JSON representation of a user's lesson progress.
type ProgressPayload struct {
	CurrentStep           int      `json:"current_step"`
	PlaySeconds           int      `json:"play_seconds"`
	CompletedInteractions []string `json:"completed_interactions"`
	Status                string   `json:"status"`
	UpdatedAt             string   `json:"updated_at"`
}

// UpdateProgressRequest represents POST /api/v1/lessons/:id/progress.
type UpdateProgressRequest struct {
	CurrentStep           int      `json:"current_step" binding:"required,min=1"`
	PlaySeconds           int      `json:"play_seconds" binding:"min=0"`
	CompletedInteractions []string `json:"completed_interactions"`
	Status                string   `json:"status"`
}

// SpeechScoreRequest represents POST /api/v1/speech/score.
type SpeechScoreRequest struct {
	TargetText      string `json:"target_text" binding:"required"`
	AudioDurationMs int    `json:"audio_duration_ms"`
}

// SpeechScoreResponse represents POST /api/v1/speech/score response payload.
type SpeechScoreResponse struct {
	Score    int    `json:"score"`
	Stars    int    `json:"stars"`
	Passed   bool   `json:"passed"`
	Feedback string `json:"feedback"`
}

// BGMConfig configures background music and audio ducking.
type BGMConfig struct {
	URL           string  `json:"url"`
	NormalVolume  float64 `json:"normal_volume"`
	DuckingVolume float64 `json:"ducking_volume"`
}

// VocabItem represents a vocabulary entry in LessonSchemaV1.
type VocabItem struct {
	VocabID   string `json:"vocab_id"`
	Word      string `json:"word"`
	Phonetic  string `json:"phonetic"`
	MeaningZH string `json:"meaning_zh"`
	ImageURL  string `json:"image_url"`
	AudioURL  string `json:"audio_url"`
}

// GrammarPoint represents a grammar/sentence pattern entry in LessonSchemaV1.
type GrammarPoint struct {
	GrammarID string `json:"grammar_id"`
	Pattern   string `json:"pattern"`
	Example   string `json:"example"`
}

// ChoiceOption represents a selectable option in quiz_choice or fallback_choice.
type ChoiceOption struct {
	ID        string `json:"id"`
	Label     string `json:"label"`
	ImageURL  string `json:"image_url"`
	IsCorrect bool   `json:"is_correct"`
}

// QuizChoicePayload holds options for an interactive choice overlay.
type QuizChoicePayload struct {
	QuestionText   string         `json:"question_text"`
	PromptAudioURL string         `json:"prompt_audio_url"`
	Options        []ChoiceOption `json:"options"`
}

// FollowReadPayload holds settings and fallback choice for follow_read overlay.
type FollowReadPayload struct {
	TargetText               string             `json:"target_text"`
	RecordCamera             bool               `json:"record_camera"`
	PassScore                int                `json:"pass_score"`
	StarScore                int                `json:"star_score"`
	MaxASRFailBeforeFallback int                `json:"max_asr_fail_before_fallback"`
	FallbackChoice           *QuizChoicePayload `json:"fallback_choice"`
}

// StepInteraction represents an overlay trigger inside a video step.
type StepInteraction struct {
	InteractionID  string `json:"interaction_id"`
	TriggerAtSec   int    `json:"trigger_at_sec"`
	PauseVideo     bool   `json:"pause_video"`
	OverlayType    string `json:"overlay_type"`
	StayTimeoutSec int    `json:"stay_timeout_sec"`
	KnowledgeID    string `json:"knowledge_id"`

	// quiz_choice fields
	QuestionText   string         `json:"question_text,omitempty"`
	PromptAudioURL string         `json:"prompt_audio_url,omitempty"`
	Options        []ChoiceOption `json:"options,omitempty"`

	// follow_read fields
	TargetText               string             `json:"target_text,omitempty"`
	RecordCamera             bool               `json:"record_camera,omitempty"`
	PassScore                int                `json:"pass_score,omitempty"`
	StarScore                int                `json:"star_score,omitempty"`
	MaxASRFailBeforeFallback int                `json:"max_asr_fail_before_fallback,omitempty"`
	FallbackChoice           *QuizChoicePayload `json:"fallback_choice,omitempty"`
}

// LessonStep represents one step inside LessonSchemaV1.
type LessonStep struct {
	StepIndex    int               `json:"step_index"`
	StepID       string            `json:"step_id"`
	Type         string            `json:"type"`
	Title        string            `json:"title"`
	Duration     int               `json:"duration"`
	ResourceURL  string            `json:"resource_url"`
	SubtitleVTT  string            `json:"subtitle_vtt"`
	AllowSpeed   []float64         `json:"allow_speed"`
	Interactions []StepInteraction `json:"interactions"`
}

// LessonSchemaV1 is the canonical locked lesson configuration schema (v1.0).
type LessonSchemaV1 struct {
	SchemaVersion    string         `json:"schema_version"`
	ID               string         `json:"id"`
	Level            string         `json:"level"`
	Title            string         `json:"title"`
	LessonType       string         `json:"lesson_type"`
	Duration         int            `json:"duration"`
	CharacterDefault string         `json:"character_default"`
	BGM              BGMConfig      `json:"bgm"`
	VocabList        []VocabItem    `json:"vocab_list"`
	GrammarPoints    []GrammarPoint `json:"grammar_points"`
	Steps            []LessonStep   `json:"steps"`
}

// LessonSummary represents a compact lesson item inside a course level.
type LessonSummary struct {
	ID         string `json:"id"`
	Level      string `json:"level"`
	Title      string `json:"title"`
	LessonType string `json:"lesson_type"`
	Duration   int    `json:"duration"`
}

// CourseLevel represents one stage level (L1, L2) in GET /api/v1/courses/levels.
type CourseLevel struct {
	Level   string          `json:"level"`
	Title   string          `json:"title"`
	Lessons []LessonSummary `json:"lessons"`
}

// LevelsResponse represents GET /api/v1/courses/levels response payload.
type LevelsResponse struct {
	Levels []CourseLevel `json:"levels"`
}

// LessonDetailResponse returns the full LessonSchemaV1 plus user progress.
type LessonDetailResponse struct {
	SchemaVersion    string          `json:"schema_version"`
	ID               string          `json:"id"`
	Level            string          `json:"level"`
	Title            string          `json:"title"`
	LessonType       string          `json:"lesson_type"`
	Duration         int             `json:"duration"`
	VideoURL         string          `json:"video_url"`
	CharacterDefault string          `json:"character_default"`
	BGM              BGMConfig       `json:"bgm"`
	VocabList        []VocabItem     `json:"vocab_list"`
	GrammarPoints    []GrammarPoint  `json:"grammar_points"`
	Steps            []LessonStep    `json:"steps"`
	Progress         ProgressPayload `json:"progress"`
}
