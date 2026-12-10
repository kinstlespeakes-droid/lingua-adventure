package course

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"time"

	"lingua_adventure/server/internal/common"

	"gorm.io/gorm"
	"gorm.io/gorm/clause"
)

var ErrLessonNotFound = errors.New("lesson not found")

const DefaultLocalVideoURL = "http://localhost:8080/static/videos/milo_morning.mp4"
const DefaultMorningWordsVideoURL = "http://localhost:8080/static/videos/milo_morning_words.mp4"

// Repository defines read, progress, and seed operations for courses and lessons.
type Repository interface {
	ListLessons(ctx context.Context) ([]Lesson, error)
	GetLessonByID(ctx context.Context, id string) (Lesson, error)
	GetLessonProgress(ctx context.Context, userID uint64, lessonID string) (*LessonProgress, error)
	UpsertLessonProgress(ctx context.Context, progress LessonProgress) (LessonProgress, error)
}

// GormRepository implements Repository backed by PostgreSQL via Gorm.
type GormRepository struct {
	db *gorm.DB
}

func NewGormRepository(db *gorm.DB) *GormRepository {
	return &GormRepository{db: db}
}

func (r *GormRepository) ListLessons(ctx context.Context) ([]Lesson, error) {
	var lessons []Lesson
	if err := r.db.WithContext(ctx).Order("id asc").Find(&lessons).Error; err != nil {
		return nil, err
	}
	return lessons, nil
}

func (r *GormRepository) GetLessonByID(ctx context.Context, id string) (Lesson, error) {
	var lesson Lesson
	err := r.db.WithContext(ctx).Where("id = ?", id).First(&lesson).Error
	if errors.Is(err, gorm.ErrRecordNotFound) {
		return Lesson{}, ErrLessonNotFound
	}
	if err != nil {
		return Lesson{}, err
	}
	return lesson, nil
}

func (r *GormRepository) GetLessonProgress(ctx context.Context, userID uint64, lessonID string) (*LessonProgress, error) {
	var prog LessonProgress
	err := r.db.WithContext(ctx).
		Where("user_id = ? AND lesson_id = ?", userID, lessonID).
		First(&prog).Error
	if errors.Is(err, gorm.ErrRecordNotFound) {
		return nil, nil
	}
	if err != nil {
		return nil, err
	}
	return &prog, nil
}

func (r *GormRepository) UpsertLessonProgress(ctx context.Context, progress LessonProgress) (LessonProgress, error) {
	progress.UpdatedAt = time.Now().UTC()
	err := r.db.WithContext(ctx).
		Clauses(clause.OnConflict{
			Columns: []clause.Column{{Name: "user_id"}, {Name: "lesson_id"}},
			DoUpdates: clause.AssignmentColumns([]string{
				"current_step",
				"play_seconds",
				"completed_interactions",
				"status",
				"updated_at",
			}),
		}).
		Create(&progress).Error
	if err != nil {
		return LessonProgress{}, err
	}
	return progress, nil
}

const sampleStoryVTT = `WEBVTT

00:00:00.000 --> 00:00:04.500
Hello! Look at Milo in the sunny park.

00:00:04.500 --> 00:00:11.500
Milo waves his hand and says, "Hello, I am Milo!"

00:00:11.500 --> 00:00:20.000
Now it is your turn! Say "Hello, I am Milo!" out loud.

00:00:20.000 --> 00:00:35.000
Great job, explorer! Let's keep watching the adventure.
`

const morningSongVTT = `WEBVTT

00:00:00.000 --> 00:00:05.000
Good morning! Look at the bright yellow sun!

00:00:05.000 --> 00:00:12.000
Milo wakes up happy and waves his paw!

00:00:12.000 --> 00:00:22.000
Sing together: Good morning, Milo! Good morning, sun!

00:00:22.000 --> 00:00:32.000
Time to learn our morning words!
`

const morningWordsVTT = `WEBVTT

00:00:00.000 --> 00:00:40.000
Today's first word: sun (太阳)! Say: sun!

00:00:40.000 --> 00:01:20.000
Second word: morning (早上)! Say: morning!

00:01:20.000 --> 00:02:15.000
Third word: milk (牛奶)! I drink warm milk!
`

const morningSentenceVTT = `WEBVTT

00:00:00.000 --> 00:00:07.500
Listen to Milo's morning sentence:

00:00:07.500 --> 00:00:18.000
Good morning! I drink milk every day.

00:00:18.000 --> 00:00:30.000
Awesome speaking, little explorer!
`

// DefaultSeedSchemas builds Schema V1 definitions for L1_01 and L1_02 (both 5-unit standard_25m).
func DefaultSeedSchemas(ossClient *common.OSSClient) []LessonSchemaV1 {
	videoURL := DefaultLocalVideoURL
	if ossClient != nil && ossClient.IsConfigured() {
		videoURL = ossClient.ResolveVideoURL("", "lessons/L1_01/index.m3u8")
	}

	l101 := LessonSchemaV1{
		SchemaVersion:    "1.0",
		ID:               "L1_01",
		Level:            "L1",
		Title:            "Hello Milo",
		LessonType:       "standard_25m",
		Duration:         1500,
		CharacterDefault: "milo",
		BGM: BGMConfig{
			URL:           "",
			NormalVolume:  0.3,
			DuckingVolume: 0.08,
		},
		VocabList: []VocabItem{
			{VocabID: "V_HELLO", Word: "hello", Phonetic: "/həˈləʊ/", MeaningZH: "你好"},
			{VocabID: "V_MILO", Word: "Milo", Phonetic: "/ˈmaɪləʊ/", MeaningZH: "米洛（小狮子）"},
		},
		GrammarPoints: []GrammarPoint{
			{GrammarID: "G_GREET_01", Pattern: "Hello, I am ...", Example: "Hello, I am Milo!"},
		},
		Steps: []LessonStep{
			{
				StepIndex:   1,
				StepID:      "L1_01_S1",
				Type:        "warmup_video",
				Title:       "1. Warm Up",
				Duration:    120,
				ResourceURL: videoURL,
				SubtitleVTT: "WEBVTT\n\n00:00:00.000 --> 00:00:12.000\nWelcome! Let's warm up with Milo.\n",
				AllowSpeed:  []float64{0.75, 1.0, 1.25},
			},
			{
				StepIndex:   2,
				StepID:      "L1_01_S2",
				Type:        "story_video_overlay",
				Title:       "2. Story",
				Duration:    300,
				ResourceURL: videoURL,
				SubtitleVTT: sampleStoryVTT,
				AllowSpeed:  []float64{0.75, 1.0, 1.25},
				Interactions: []StepInteraction{
					{
						InteractionID:  "INT_L1_01_Q1",
						TriggerAtSec:   5,
						PauseVideo:     true,
						OverlayType:    "quiz_choice",
						StayTimeoutSec: 20,
						KnowledgeID:    "V_HELLO",
						QuestionText:   "What does Milo say when he waves?",
						Options: []ChoiceOption{
							{ID: "opt_a", Label: "Hello!", IsCorrect: true},
							{ID: "opt_b", Label: "Goodbye!", IsCorrect: false},
						},
					},
					{
						InteractionID:            "INT_L1_01_F1",
						TriggerAtSec:             12,
						PauseVideo:               true,
						OverlayType:              "follow_read",
						StayTimeoutSec:           25,
						KnowledgeID:              "G_GREET_01",
						TargetText:               "Hello, I am Milo!",
						RecordCamera:             false,
						PassScore:                60,
						StarScore:                85,
						MaxASRFailBeforeFallback: 2,
						FallbackChoice: &QuizChoicePayload{
							QuestionText: "Tap the sentence Milo just said:",
							Options: []ChoiceOption{
								{ID: "fb_a", Label: "Hello, I am Milo!", IsCorrect: true},
								{ID: "fb_b", Label: "Good night, Luna!", IsCorrect: false},
							},
						},
					},
				},
			},
			{
				StepIndex:   3,
				StepID:      "L1_01_S3",
				Type:        "vocab_drill",
				Title:       "3. Words",
				Duration:    300,
				ResourceURL: videoURL,
				SubtitleVTT: "WEBVTT\n\n00:00:00.000 --> 00:00:12.000\nRepeat after me: hello, Milo!\n",
				AllowSpeed:  []float64{0.75, 1.0, 1.25},
			},
			{
				StepIndex: 4,
				StepID:    "L1_01_S4",
				Type:      "ai_dialogue_slot",
				Title:     "4. Talk with Milo",
				Duration:  300,
			},
			{
				StepIndex: 5,
				StepID:    "L1_01_S5",
				Type:      "wrap_up_game",
				Title:     "5. Game",
				Duration:  480,
			},
		},
	}

	wordsVideoURL := DefaultMorningWordsVideoURL
	if ossClient != nil && ossClient.IsConfigured() {
		wordsVideoURL = ossClient.ResolveVideoURL("", "lessons/L1_02/words.m3u8")
	}

	l102 := LessonSchemaV1{
		SchemaVersion:    "1.0",
		ID:               "L1_02",
		Level:            "L1",
		Title:            "Milo's Morning",
		LessonType:       "standard_25m",
		Duration:         1500,
		CharacterDefault: "milo",
		BGM: BGMConfig{
			URL:           "",
			NormalVolume:  0.3,
			DuckingVolume: 0.08,
		},
		VocabList: []VocabItem{
			{VocabID: "V_SUN", Word: "sun", Phonetic: "/sʌn/", MeaningZH: "太阳"},
			{VocabID: "V_MORNING", Word: "morning", Phonetic: "/ˈmɔːnɪŋ/", MeaningZH: "早上"},
			{VocabID: "V_MILK", Word: "milk", Phonetic: "/mɪlk/", MeaningZH: "牛奶"},
			{VocabID: "V_BRUSH", Word: "brush", Phonetic: "/brʌʃ/", MeaningZH: "刷牙"},
		},
		GrammarPoints: []GrammarPoint{
			{GrammarID: "G_MORNING_01", Pattern: "Good morning! I drink ...", Example: "Good morning! I drink milk."},
		},
		Steps: []LessonStep{
			{
				StepIndex:   1,
				StepID:      "L1_02_S1",
				Type:        "warmup_video",
				Title:       "1. 热身歌曲",
				Duration:    300,
				ResourceURL: videoURL,
				SubtitleVTT: morningSongVTT,
				AllowSpeed:  []float64{0.75, 1.0, 1.25},
			},
			{
				StepIndex:   2,
				StepID:      "L1_02_S2",
				Type:        "vocab_drill",
				Title:       "2. 单词学习",
				Duration:    300,
				ResourceURL: wordsVideoURL,
				SubtitleVTT: morningWordsVTT,
				AllowSpeed:  []float64{0.75, 1.0, 1.25},
				Interactions: []StepInteraction{
					{
						InteractionID:            "INT_L1_02_W1",
						TriggerAtSec:             10,
						PauseVideo:               true,
						OverlayType:              "follow_read",
						StayTimeoutSec:           25,
						KnowledgeID:              "V_SUN",
						TargetText:               "sun",
						RecordCamera:             false,
						PassScore:                60,
						StarScore:                85,
						MaxASRFailBeforeFallback: 2,
						FallbackChoice: &QuizChoicePayload{
							QuestionText: "Tap the word for 太阳:",
							Options: []ChoiceOption{
								{ID: "w_sun", Label: "sun (太阳)", IsCorrect: true},
								{ID: "w_milk", Label: "milk (牛奶)", IsCorrect: false},
								{ID: "w_brush", Label: "brush (刷牙)", IsCorrect: false},
							},
						},
					},
					{
						InteractionID:            "INT_L1_02_W2",
						TriggerAtSec:             45,
						PauseVideo:               true,
						OverlayType:              "follow_read",
						StayTimeoutSec:           25,
						KnowledgeID:              "V_MORNING",
						TargetText:               "morning",
						RecordCamera:             false,
						PassScore:                60,
						StarScore:                85,
						MaxASRFailBeforeFallback: 2,
						FallbackChoice: &QuizChoicePayload{
							QuestionText: "Tap the word for 早上:",
							Options: []ChoiceOption{
								{ID: "w_morning", Label: "morning (早上)", IsCorrect: true},
								{ID: "w_sun2", Label: "sun (太阳)", IsCorrect: false},
							},
						},
					},
					{
						InteractionID:            "INT_L1_02_W3",
						TriggerAtSec:             85,
						PauseVideo:               true,
						OverlayType:              "follow_read",
						StayTimeoutSec:           25,
						KnowledgeID:              "V_MILK",
						TargetText:               "milk",
						RecordCamera:             false,
						PassScore:                60,
						StarScore:                85,
						MaxASRFailBeforeFallback: 2,
						FallbackChoice: &QuizChoicePayload{
							QuestionText: "Tap the word for 牛奶:",
							Options: []ChoiceOption{
								{ID: "w_milk3", Label: "milk (牛奶)", IsCorrect: true},
								{ID: "w_brush3", Label: "brush (刷牙)", IsCorrect: false},
							},
						},
					},
				},
			},
			{
				StepIndex:   3,
				StepID:      "L1_02_S3",
				Type:        "story_video_overlay",
				Title:       "3. 句型跟读",
				Duration:    300,
				ResourceURL: videoURL,
				SubtitleVTT: morningSentenceVTT,
				AllowSpeed:  []float64{0.75, 1.0, 1.25},
				Interactions: []StepInteraction{
					{
						InteractionID:            "INT_L1_02_S1",
						TriggerAtSec:             8,
						PauseVideo:               true,
						OverlayType:              "follow_read",
						StayTimeoutSec:           25,
						KnowledgeID:              "G_MORNING_01",
						TargetText:               "Good morning! I drink milk.",
						RecordCamera:             false,
						PassScore:                60,
						StarScore:                85,
						MaxASRFailBeforeFallback: 2,
						FallbackChoice: &QuizChoicePayload{
							QuestionText: "What does Milo drink in the morning?",
							Options: []ChoiceOption{
								{ID: "s_milk", Label: "Good morning! I drink milk.", IsCorrect: true},
								{ID: "s_night", Label: "Good night! I sleep.", IsCorrect: false},
							},
						},
					},
				},
			},
			{
				StepIndex: 4,
				StepID:    "L1_02_S4",
				Type:      "ai_dialogue_slot",
				Title:     "4. 情景对话",
				Duration:  300,
			},
			{
				StepIndex: 5,
				StepID:    "L1_02_S5",
				Type:      "wrap_up_game",
				Title:     "5. 游戏复习",
				Duration:  300,
			},
		},
	}

	schemas := []LessonSchemaV1{l101, l102}

	extraLessons := []struct {
		id    string
		title string
		word  string
		zh    string
	}{
		{"L1_03", "Farm Animals", "cow", "奶牛"},
		{"L1_04", "Colors Around Us", "red", "红色"},
		{"L1_05", "Count With Milo", "three", "三"},
		{"L1_06", "Happy Family", "mom", "妈妈"},
		{"L1_07", "Yummy Fruits", "apple", "苹果"},
		{"L1_08", "My Classroom", "book", "书本"},
		{"L1_09", "Weather Fun", "rain", "下雨"},
		{"L1_10", "Play With Toys", "ball", "球"},
		{"L1_11", "Body & Move", "jump", "跳跃"},
		{"L1_12", "Bedtime Story", "moon", "月亮"},
	}

	for _, item := range extraLessons {
		vocabID := "V_" + item.id
		schemas = append(schemas, LessonSchemaV1{
			SchemaVersion:    "1.0",
			ID:               item.id,
			Level:            "L1",
			Title:            item.title,
			LessonType:       "standard_25m",
			Duration:         1500,
			CharacterDefault: "milo",
			BGM: BGMConfig{
				NormalVolume:  0.3,
				DuckingVolume: 0.08,
			},
			VocabList: []VocabItem{
				{VocabID: vocabID, Word: item.word, MeaningZH: item.zh},
			},
			GrammarPoints: []GrammarPoint{
				{GrammarID: "G_" + item.id, Pattern: "Look! It is ...", Example: "Look! It is " + item.word + "."},
			},
			Steps: []LessonStep{
				{StepIndex: 1, StepID: item.id + "_S1", Type: "warmup_video", Title: "1. 热身歌曲", Duration: 300, ResourceURL: videoURL, AllowSpeed: []float64{0.75, 1.0, 1.25}},
				{StepIndex: 2, StepID: item.id + "_S2", Type: "vocab_drill", Title: "2. 单词学习", Duration: 300, ResourceURL: wordsVideoURL, AllowSpeed: []float64{0.75, 1.0, 1.25}},
				{StepIndex: 3, StepID: item.id + "_S3", Type: "story_video_overlay", Title: "3. 句型跟读", Duration: 300, ResourceURL: videoURL, AllowSpeed: []float64{0.75, 1.0, 1.25}},
				{StepIndex: 4, StepID: item.id + "_S4", Type: "ai_dialogue_slot", Title: "4. 情景对话", Duration: 300},
				{StepIndex: 5, StepID: item.id + "_S5", Type: "wrap_up_game", Title: "5. 游戏复习", Duration: 300},
			},
		})
	}

	return schemas
}

// DefaultSeedLessons converts DefaultSeedSchemas to database Lesson rows, validating every seed against Schema V1.
func DefaultSeedLessons(ossClient *common.OSSClient) ([]Lesson, error) {
	schemas := DefaultSeedSchemas(ossClient)
	lessons := make([]Lesson, 0, len(schemas))
	for _, s := range schemas {
		if err := ValidateLessonStruct(s); err != nil {
			return nil, fmt.Errorf("invalid seed lesson %s: %w", s.ID, err)
		}
		raw, err := json.Marshal(s)
		if err != nil {
			return nil, fmt.Errorf("marshal seed lesson %s: %w", s.ID, err)
		}
		videoURL := DefaultLocalVideoURL
		if len(s.Steps) > 0 && s.Steps[0].ResourceURL != "" {
			videoURL = s.Steps[0].ResourceURL
		}
		lessons = append(lessons, Lesson{
			ID:        s.ID,
			Level:     s.Level,
			Title:     s.Title,
			Duration:  s.Duration,
			VideoURL:  videoURL,
			StepsJSON: string(raw),
		})
	}
	return lessons, nil
}

// SeedLessons inserts or upgrades Sprint 2 sample lessons idempotently on startup after Schema V1 validation.
func SeedLessons(ctx context.Context, db *gorm.DB, ossClient *common.OSSClient) error {
	lessons, err := DefaultSeedLessons(ossClient)
	if err != nil {
		return err
	}
	for _, item := range lessons {
		if err := db.WithContext(ctx).Save(&item).Error; err != nil {
			return err
		}
	}
	return nil
}
