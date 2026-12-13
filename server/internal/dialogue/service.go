package dialogue

import (
	"context"
	_ "embed"
	"encoding/json"
	"os"
	"strings"
	"sync"
	"time"
)

//go:embed knowledge_base.json
var embeddedKB []byte

//go:embed characters.json
var embeddedCharacters []byte

type CharacterCard struct {
	ID             string   `json:"id"`
	Name           string   `json:"name"`
	Animal         string   `json:"animal"`
	Personality    string   `json:"personality"`
	Tone           string   `json:"tone"`
	Catchphrase    string   `json:"catchphrase"`
	ForbiddenWords []string `json:"forbidden_words"`
	Accessory      string   `json:"accessory"`
	AgeStyle6_8    string   `json:"age_style_6_8"`
	AgeStyle9_12   string   `json:"age_style_9_12"`
}

type charactersFile struct {
	Characters map[string]CharacterCard `json:"characters"`
}

type KBEntry struct {
	Keywords      []string `json:"keywords"`
	MiloVariants  []string `json:"milo_variants"`
	LunaVariants  []string `json:"luna_variants"`
	BrunoVariants []string `json:"bruno_variants"`
	OllieVariants []string `json:"ollie_variants"`
	RubyVariants  []string `json:"ruby_variants"`
	MiaVariants   []string `json:"mia_variants"`
}

type LessonKB struct {
	DefaultWord string    `json:"default_word"`
	Entries     []KBEntry `json:"entries"`
}

type KnowledgeBase struct {
	Lessons map[string]LessonKB `json:"lessons"`
}

// ChatRequest matches POST /api/v1/dialogue/chat contract.
type ChatRequest struct {
	LessonID    string `json:"lesson_id"`
	CharacterID string `json:"character_id"`
	Text        string `json:"text" binding:"required"`
}

// ChatResponse matches POST /api/v1/dialogue/chat JSON response contract.
type ChatResponse struct {
	AIText string `json:"ai_text"`
}

// DialogueLogEntry stores a desensitized audit record for Parent Report inspection.
type DialogueLogEntry struct {
	Timestamp   time.Time `json:"timestamp"`
	UserID      uint64    `json:"user_id"`
	LessonID    string    `json:"lesson_id"`
	CharacterID string    `json:"character_id"`
	Blocked     bool      `json:"blocked"`
	Reason      string    `json:"reason,omitempty"`
	Preview     string    `json:"preview"`
}

type Service struct {
	kb           KnowledgeBase
	characters   map[string]CharacterCard
	moderator    ContentModerator
	llm          LLMProvider
	llmKey       string
	mu           sync.Mutex
	wordCounters map[string]int
	logs         []DialogueLogEntry
}

func NewService() (*Service, error) {
	var kb KnowledgeBase
	if err := json.Unmarshal(embeddedKB, &kb); err != nil {
		return nil, err
	}
	var cf charactersFile
	if err := json.Unmarshal(embeddedCharacters, &cf); err != nil {
		return nil, err
	}
	return &Service{
		kb:           kb,
		characters:   cf.Characters,
		moderator:    NewLocalEnhancedModerator(),
		llm:          &MockLLMProvider{},
		llmKey:       os.Getenv("LLM_API_KEY"),
		wordCounters: make(map[string]int),
		logs:         make([]DialogueLogEntry, 0, 64),
	}, nil
}

var allowedInClassHints = []string{
	"what is", "how to", "say ", "read ", "spell ", "word", "english", "hello", "hi",
	"milo", "luna", "bruno", "ollie", "ruby", "mia",
	"sun", "morning", "milk", "brush", "cat", "dog",
	"怎么读", "什么意思", "单词", "英语", "句子", "造句",
}

func normalizeCharacterID(raw string) string {
	switch strings.ToLower(strings.TrimSpace(raw)) {
	case "luna", "bruno", "ollie", "ruby", "mia":
		return strings.ToLower(strings.TrimSpace(raw))
	default:
		return "milo"
	}
}

func (s *Service) cardFor(charID string) CharacterCard {
	if c, ok := s.characters[charID]; ok {
		return c
	}
	return s.characters["milo"]
}

func maskPreview(raw string) string {
	runes := []rune(strings.TrimSpace(raw))
	if len(runes) <= 12 {
		return string(runes)
	}
	return string(runes[:12]) + "..."
}

func (s *Service) appendLog(entry DialogueLogEntry) {
	s.mu.Lock()
	defer s.mu.Unlock()
	if len(s.logs) >= 200 {
		s.logs = s.logs[1:]
	}
	s.logs = append(s.logs, entry)
}

func (s *Service) GetLogs(userID uint64) []DialogueLogEntry {
	s.mu.Lock()
	defer s.mu.Unlock()
	out := make([]DialogueLogEntry, 0, len(s.logs))
	for _, l := range s.logs {
		if userID == 0 || l.UserID == userID {
			out = append(out, l)
		}
	}
	return out
}

func (s *Service) ClearUserLogs(userID uint64) {
	s.mu.Lock()
	defer s.mu.Unlock()
	filtered := s.logs[:0]
	for _, l := range s.logs {
		if l.UserID != userID {
			filtered = append(filtered, l)
		}
	}
	s.logs = filtered
}

func (s *Service) Reply(ctx context.Context, req ChatRequest) ChatResponse {
	return s.ReplyForUser(ctx, 0, req)
}

// ReplyForUser evaluates input moderation, local KB, layered LLM abstraction, and output moderation.
func (s *Service) ReplyForUser(ctx context.Context, userID uint64, req ChatRequest) ChatResponse {
	lessonID := strings.ToUpper(strings.TrimSpace(req.LessonID))
	if lessonID == "" {
		lessonID = "L1_02"
	}
	charID := normalizeCharacterID(req.CharacterID)
	card := s.cardFor(charID)
	text := strings.TrimSpace(req.Text)
	lower := strings.ToLower(text)

	lessonKB, ok := s.kb.Lessons[lessonID]
	if !ok {
		lessonKB = s.kb.Lessons["L1_02"]
	}
	defaultWord := lessonKB.DefaultWord
	if defaultWord == "" {
		defaultWord = "sun"
	}

	// 1. Input content safety & guardrail check
	if mod := s.moderator.CheckInput(ctx, text); !mod.Allowed {
		s.appendLog(DialogueLogEntry{
			Timestamp:   time.Now().UTC(),
			UserID:      userID,
			LessonID:    lessonID,
			CharacterID: charID,
			Blocked:     true,
			Reason:      mod.Reason,
			Preview:     "[已拦截]",
		})
		return ChatResponse{AIText: pullBackReply(defaultWord)}
	}

	var candidate string
	// 2. Local JSON knowledge base exact/keyword lookup (with per-(character, word) rotating variants)
	if reply, found := s.matchLessonKB(lessonKB, lower, charID); found {
		candidate = reply
	} else {
		for _, otherKB := range s.kb.Lessons {
			if reply, found := s.matchLessonKB(otherKB, lower, charID); found {
				candidate = reply
				break
			}
		}
	}

	// 3. Layered fallback: check if question is a valid L1-L2 class extension
	if candidate == "" {
		inScope := false
		for _, hint := range allowedInClassHints {
			if strings.Contains(lower, hint) {
				inScope = true
				break
			}
		}
		if !inScope {
			s.appendLog(DialogueLogEntry{
				Timestamp:   time.Now().UTC(),
				UserID:      userID,
				LessonID:    lessonID,
				CharacterID: charID,
				Blocked:     true,
				Reason:      "off_topic",
				Preview:     "[课外引导]",
			})
			return ChatResponse{AIText: pullBackReply(defaultWord)}
		}
		// TODO: 换真 Key (call external LLM when s.llmKey != "" for L1-L2 extensions)
		_ = s.llmKey
		idx := s.nextCounter(charID + ":fallback:" + defaultWord)
		candidate = s.llm.GenerateExtensionReply(ctx, card, defaultWord, text, idx)
	}

	// 4. Output content moderation (always verify generated text before returning to child)
	if outMod := s.moderator.CheckOutput(ctx, candidate, card.ForbiddenWords); !outMod.Allowed {
		s.appendLog(DialogueLogEntry{
			Timestamp:   time.Now().UTC(),
			UserID:      userID,
			LessonID:    lessonID,
			CharacterID: charID,
			Blocked:     true,
			Reason:      outMod.Reason,
			Preview:     "[输出拦截]",
		})
		return ChatResponse{AIText: pullBackReply(defaultWord)}
	}

	s.appendLog(DialogueLogEntry{
		Timestamp:   time.Now().UTC(),
		UserID:      userID,
		LessonID:    lessonID,
		CharacterID: charID,
		Blocked:     false,
		Preview:     maskPreview(text),
	})
	return ChatResponse{AIText: candidate}
}

func (s *Service) nextCounter(key string) int {
	s.mu.Lock()
	defer s.mu.Unlock()
	idx := s.wordCounters[key]
	s.wordCounters[key] = idx + 1
	return idx
}

func (s *Service) matchLessonKB(kb LessonKB, lowerInput, charID string) (string, bool) {
	for _, entry := range kb.Entries {
		for _, kw := range entry.Keywords {
			if strings.Contains(lowerInput, strings.ToLower(kw)) {
				wordKey := entry.Keywords[0]
				counterKey := charID + ":" + strings.ToLower(wordKey)
				switch charID {
				case "luna":
					return s.pickVariantForKey(counterKey, entry.LunaVariants), true
				case "bruno":
					if len(entry.BrunoVariants) > 0 {
						return s.pickVariantForKey(counterKey, entry.BrunoVariants), true
					}
				case "ollie":
					if len(entry.OllieVariants) > 0 {
						return s.pickVariantForKey(counterKey, entry.OllieVariants), true
					}
				case "ruby":
					if len(entry.RubyVariants) > 0 {
						return s.pickVariantForKey(counterKey, entry.RubyVariants), true
					}
				case "mia":
					if len(entry.MiaVariants) > 0 {
						return s.pickVariantForKey(counterKey, entry.MiaVariants), true
					}
				}
				return s.pickVariantForKey(counterKey, entry.MiloVariants), true
			}
		}
	}
	return "", false
}

func (s *Service) pickVariantForKey(key string, variants []string) string {
	if len(variants) == 0 {
		return ""
	}
	idx := s.nextCounter(key)
	return variants[idx%len(variants)]
}

func pullBackReply(defaultWord string) string {
	return "That's outside our class! 我们先学 " + defaultWord + " 吧，试着问我 What is " + defaultWord + "?"
}
