package dialogue

import (
	"context"
	_ "embed"
	"encoding/json"
	"os"
	"strings"
	"sync"
)

//go:embed knowledge_base.json
var embeddedKB []byte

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

type Service struct {
	kb           KnowledgeBase
	llmKey       string
	mu           sync.Mutex
	wordCounters map[string]int
}

func NewService() (*Service, error) {
	var kb KnowledgeBase
	if err := json.Unmarshal(embeddedKB, &kb); err != nil {
		return nil, err
	}
	return &Service{
		kb:           kb,
		llmKey:       os.Getenv("LLM_API_KEY"),
		wordCounters: make(map[string]int),
	}, nil
}

var blockedTopics = []string{
	"violence", "kill", "gun", "weapon", "blood", "politics", "president",
	"stock", "crypto", "bitcoin", "sex", "adult", "homework cheat",
	"暴力", "政治", "色情", "股票", "比特币", "游戏外挂", "打架", "杀人",
	"minecraft", "王者荣耀", "原神", "lol", "football", "soccer", "math",
	"玩什么游戏", "喜欢玩", "什么游戏",
}

var allowedInClassHints = []string{
	"what is", "how to", "say ", "read ", "spell ", "word", "english", "hello", "hi",
	"milo", "luna", "sun", "morning", "milk", "brush", "cat", "dog",
	"怎么读", "什么意思", "单词", "英语", "句子",
}

func normalizeCharacterID(raw string) string {
	switch strings.ToLower(strings.TrimSpace(raw)) {
	case "luna", "bruno", "ollie", "ruby", "mia":
		return strings.ToLower(strings.TrimSpace(raw))
	default:
		return "milo"
	}
}

// Reply evaluates safety guardrails, local JSON knowledge base with per-(character, word) rotating variants, and character tone (<=2 sentences).
func (s *Service) Reply(_ context.Context, req ChatRequest) ChatResponse {
	lessonID := strings.ToUpper(strings.TrimSpace(req.LessonID))
	if lessonID == "" {
		lessonID = "L1_02"
	}
	charID := normalizeCharacterID(req.CharacterID)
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

	// 1. Sensitive & off-topic guardrail
	for _, blocked := range blockedTopics {
		if strings.Contains(lower, blocked) {
			return ChatResponse{AIText: pullBackReply(defaultWord)}
		}
	}

	// 2. Local JSON knowledge base exact/keyword lookup (with rotating variants)
	if reply, found := s.matchLessonKB(lessonKB, lower, charID); found {
		return ChatResponse{AIText: reply}
	}
	for _, otherKB := range s.kb.Lessons {
		if reply, found := s.matchLessonKB(otherKB, lower, charID); found {
			return ChatResponse{AIText: reply}
		}
	}

	// 3. Check if question is a valid L1-L2 class extension
	inScope := false
	for _, hint := range allowedInClassHints {
		if strings.Contains(lower, hint) {
			inScope = true
			break
		}
	}
	if !inScope {
		return ChatResponse{AIText: pullBackReply(defaultWord)}
	}

	// TODO: 换真 Key (call external LLM when s.llmKey != "" for L1-L2 extensions)
	_ = s.llmKey
	key := charID + ":fallback:" + defaultWord
	switch charID {
	case "luna":
		return ChatResponse{
			AIText: s.pickVariantForKey(key, []string{
				"Meow~ Let's practice '" + defaultWord + "' together! 我们一起来读一读 " + defaultWord + " 吧~",
				"Meow~ Try saying '" + defaultWord + "' softly after Luna! 跟着 Luna 轻声读一遍 " + defaultWord + "~",
			}),
		}
	case "bruno":
		return ChatResponse{
			AIText: s.pickVariantForKey(key, []string{
				"Hmm~ Let's practice '" + defaultWord + "' steadily! 跟着小熊 Bruno 稳稳地读 " + defaultWord + "！",
				"Steady! Say '" + defaultWord + "' step by step with Bruno! 一步步把 " + defaultWord + " 念准哦！",
			}),
		}
	case "ollie":
		return ChatResponse{
			AIText: s.pickVariantForKey(key, []string{
				"Hoo-hoo! Let's explore '" + defaultWord + "' together! 好奇宝宝 Ollie 陪你一起读 " + defaultWord + "！",
				"Hoo! Can you say '" + defaultWord + "' clearly? 跟 Ollie 一起清亮地读出 " + defaultWord + "！",
			}),
		}
	case "ruby":
		return ChatResponse{
			AIText: s.pickVariantForKey(key, []string{
				"Yay! Let's say '" + defaultWord + "' happily! 小兔子 Ruby 陪你开心读 " + defaultWord + "！",
				"Hop, hop! Try saying '" + defaultWord + "' brightly! 跟着 Ruby 活泼地读出 " + defaultWord + "！",
			}),
		}
	case "mia":
		return ChatResponse{
			AIText: s.pickVariantForKey(key, []string{
				"Aww~ Let's say '" + defaultWord + "' gently! 小熊猫 Mia 轻轻陪你念 " + defaultWord + "~",
				"Sweet~ Follow Mia and read '" + defaultWord + "' softly! 跟着 Mia 温柔地读一遍 " + defaultWord + "~",
			}),
		}
	default:
		return ChatResponse{
			AIText: s.pickVariantForKey(key, []string{
				"Roar! Great question! Try saying '" + defaultWord + "' loudly with Milo! 试着大声念出 " + defaultWord + " 吧！",
				"Roar! Let's shout '" + defaultWord + "' together! 跟 Milo 一起元气满满读 " + defaultWord + "！",
			}),
		}
	}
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
	s.mu.Lock()
	idx := s.wordCounters[key]
	s.wordCounters[key] = idx + 1
	s.mu.Unlock()
	return variants[idx%len(variants)]
}

func pullBackReply(defaultWord string) string {
	return "That's outside our class! 我们先学 " + defaultWord + " 吧，试着问我 What is " + defaultWord + "?"
}
