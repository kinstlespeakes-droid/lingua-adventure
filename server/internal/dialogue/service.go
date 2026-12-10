package dialogue

import (
	"context"
	_ "embed"
	"encoding/json"
	"os"
	"strings"
	"sync/atomic"
)

//go:embed knowledge_base.json
var embeddedKB []byte

type KBEntry struct {
	Keywords     []string `json:"keywords"`
	MiloVariants []string `json:"milo_variants"`
	LunaVariants []string `json:"luna_variants"`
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
	kb      KnowledgeBase
	llmKey  string
	counter atomic.Uint64
}

func NewService() (*Service, error) {
	var kb KnowledgeBase
	if err := json.Unmarshal(embeddedKB, &kb); err != nil {
		return nil, err
	}
	return &Service{
		kb:     kb,
		llmKey: os.Getenv("LLM_API_KEY"),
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

// Reply evaluates safety guardrails, local JSON knowledge base with rotating variants, and character tone (<=2 sentences).
func (s *Service) Reply(_ context.Context, req ChatRequest) ChatResponse {
	lessonID := strings.ToUpper(strings.TrimSpace(req.LessonID))
	if lessonID == "" {
		lessonID = "L1_02"
	}
	charID := strings.ToLower(strings.TrimSpace(req.CharacterID))
	if charID != "luna" {
		charID = "milo"
	}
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
	if charID == "luna" {
		return ChatResponse{
			AIText: s.pickVariant([]string{
				"Meow~ Let's practice '" + defaultWord + "' together! 我们一起来读一读 " + defaultWord + " 吧~",
				"Meow~ Try saying '" + defaultWord + "' softly after Luna! 跟着 Luna 轻声读一遍 " + defaultWord + "~",
			}),
		}
	}
	return ChatResponse{
		AIText: s.pickVariant([]string{
			"Roar! Great question! Try saying '" + defaultWord + "' loudly with Milo! 试着大声念出 " + defaultWord + " 吧！",
			"Roar! Let's shout '" + defaultWord + "' together! 跟 Milo 一起元气满满读 " + defaultWord + "！",
		}),
	}
}

func (s *Service) matchLessonKB(kb LessonKB, lowerInput, charID string) (string, bool) {
	for _, entry := range kb.Entries {
		for _, kw := range entry.Keywords {
			if strings.Contains(lowerInput, strings.ToLower(kw)) {
				if charID == "luna" {
					return s.pickVariant(entry.LunaVariants), true
				}
				return s.pickVariant(entry.MiloVariants), true
			}
		}
	}
	return "", false
}

func (s *Service) pickVariant(variants []string) string {
	if len(variants) == 0 {
		return ""
	}
	idx := s.counter.Add(1) - 1
	return variants[idx%uint64(len(variants))]
}

func pullBackReply(defaultWord string) string {
	return "That's outside our class! 我们先学 " + defaultWord + " 吧，试着问我 What is " + defaultWord + "?"
}
