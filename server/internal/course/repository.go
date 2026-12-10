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

	type extraWord struct {
		id      string
		word    string
		zh      string
	}
	extraLessons := []struct {
		id       string
		title    string
		sentence string
		words    []extraWord
	}{
		{
			id: "L1_03", title: "Farm Animals", sentence: "It is a cow.",
			words: []extraWord{
				{"V_COW", "cow", "奶牛"},
				{"V_PIG", "pig", "小猪"},
				{"V_DUCK", "duck", "小鸭"},
				{"V_SHEEP", "sheep", "绵羊"},
			},
		},
		{
			id: "L1_04", title: "Colors Around Us", sentence: "What color is it?",
			words: []extraWord{
				{"V_RED", "red", "红色"},
				{"V_BLUE", "blue", "蓝色"},
				{"V_YELLOW", "yellow", "黄色"},
				{"V_GREEN", "green", "绿色"},
			},
		},
		{
			id: "L1_05", title: "Count With Milo", sentence: "How many?",
			words: []extraWord{
				{"V_ONE", "one", "一"},
				{"V_TWO", "two", "二"},
				{"V_THREE", "three", "三"},
				{"V_FOUR", "four", "四"},
			},
		},
		{
			id: "L1_06", title: "Happy Family", sentence: "This is my mom.",
			words: []extraWord{
				{"V_MOM", "mom", "妈妈"},
				{"V_DAD", "dad", "爸爸"},
				{"V_SISTER", "sister", "姐姐"},
				{"V_BROTHER", "brother", "哥哥"},
			},
		},
		{
			id: "L1_07", title: "Yummy Fruits", sentence: "I like apples.",
			words: []extraWord{
				{"V_APPLE", "apple", "苹果"},
				{"V_BANANA", "banana", "香蕉"},
				{"V_GRAPE", "grape", "葡萄"},
				{"V_ORANGE", "orange", "橙子"},
			},
		},
		{
			id: "L1_08", title: "My Classroom", sentence: "I have a book.",
			words: []extraWord{
				{"V_BOOK", "book", "书本"},
				{"V_PEN", "pen", "钢笔"},
				{"V_DESK", "desk", "课桌"},
				{"V_BAG", "bag", "书包"},
			},
		},
		{
			id: "L1_09", title: "Weather Fun", sentence: "It is sunny.",
			words: []extraWord{
				{"V_SUNNY", "sunny", "晴天"},
				{"V_RAINY", "rainy", "下雨"},
				{"V_WINDY", "windy", "刮风"},
				{"V_CLOUDY", "cloudy", "多云"},
			},
		},
		{
			id: "L1_10", title: "Play With Toys", sentence: "Can I play?",
			words: []extraWord{
				{"V_BALL", "ball", "球"},
				{"V_CAR", "car", "小汽车"},
				{"V_DOLL", "doll", "洋娃娃"},
				{"V_KITE", "kite", "风筝"},
			},
		},
		{
			id: "L1_11", title: "Body & Move", sentence: "Touch your nose.",
			words: []extraWord{
				{"V_EYE", "eye", "眼睛"},
				{"V_EAR", "ear", "耳朵"},
				{"V_NOSE", "nose", "鼻子"},
				{"V_HAND", "hand", "小手"},
			},
		},
		{
			id: "L1_12", title: "Bedtime Story", sentence: "Good night, moon.",
			words: []extraWord{
				{"V_MOON", "moon", "月亮"},
				{"V_STAR", "star", "星星"},
				{"V_BED", "bed", "小床"},
				{"V_SLEEP", "sleep", "睡觉"},
			},
		},
	}

	for _, item := range extraLessons {
		vocabList := make([]VocabItem, 0, len(item.words))
		for _, w := range item.words {
			vocabList = append(vocabList, VocabItem{
				VocabID:   w.id,
				Word:      w.word,
				MeaningZH: w.zh,
			})
		}
		grammarID := "G_" + item.id
		w0 := item.words[0]
		w1 := item.words[1]

		wordVTT := fmt.Sprintf("WEBVTT\n\n00:00:00.000 --> 00:00:40.000\nLet's learn: %s (%s)!\n\n00:00:40.000 --> 00:01:20.000\nNext word: %s (%s)!\n", w0.word, w0.zh, w1.word, w1.zh)
		sentenceVTT := fmt.Sprintf("WEBVTT\n\n00:00:00.000 --> 00:00:30.000\nRepeat after Milo: %s\n", item.sentence)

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
			VocabList: vocabList,
			GrammarPoints: []GrammarPoint{
				{GrammarID: grammarID, Pattern: item.sentence, Example: item.sentence},
			},
			Steps: []LessonStep{
				{
					StepIndex: 1, StepID: item.id + "_S1", Type: "warmup_video", Title: "1. 热身歌曲",
					Duration: 300, ResourceURL: videoURL, SubtitleVTT: sentenceVTT, AllowSpeed: []float64{0.75, 1.0, 1.25},
				},
				{
					StepIndex: 2, StepID: item.id + "_S2", Type: "vocab_drill", Title: "2. 单词学习",
					Duration: 300, ResourceURL: wordsVideoURL, SubtitleVTT: wordVTT, AllowSpeed: []float64{0.75, 1.0, 1.25},
					Interactions: []StepInteraction{
						{
							InteractionID: "INT_" + item.id + "_W1", TriggerAtSec: 10, PauseVideo: true,
							OverlayType: "follow_read", StayTimeoutSec: 25, KnowledgeID: w0.id,
							TargetText: w0.word, PassScore: 60, StarScore: 85, MaxASRFailBeforeFallback: 2,
							FallbackChoice: &QuizChoicePayload{
								QuestionText: fmt.Sprintf("选出「%s」对应的单词：", w0.zh),
								Options: []ChoiceOption{
									{ID: "opt_a", Label: fmt.Sprintf("%s (%s)", w0.word, w0.zh), IsCorrect: true},
									{ID: "opt_b", Label: fmt.Sprintf("%s (%s)", w1.word, w1.zh), IsCorrect: false},
								},
							},
						},
					},
				},
				{
					StepIndex: 3, StepID: item.id + "_S3", Type: "story_video_overlay", Title: "3. 句型跟读",
					Duration: 300, ResourceURL: videoURL, SubtitleVTT: sentenceVTT, AllowSpeed: []float64{0.75, 1.0, 1.25},
					Interactions: []StepInteraction{
						{
							InteractionID: "INT_" + item.id + "_S1", TriggerAtSec: 8, PauseVideo: true,
							OverlayType: "follow_read", StayTimeoutSec: 25, KnowledgeID: grammarID,
							TargetText: item.sentence, PassScore: 60, StarScore: 85, MaxASRFailBeforeFallback: 2,
							FallbackChoice: &QuizChoicePayload{
								QuestionText: "选出本课核心句型：",
								Options: []ChoiceOption{
									{ID: "s_a", Label: item.sentence, IsCorrect: true},
									{ID: "s_b", Label: "Goodbye!", IsCorrect: false},
								},
							},
						},
					},
				},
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
