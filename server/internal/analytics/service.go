package analytics

import (
	"net/http"
	"strings"
	"sync"
	"time"

	"lingua_adventure/server/internal/auth"

	"github.com/gin-gonic/gin"
)

// Event represents a desensitized North Star product metric event (no child raw audio or PII).
type Event struct {
	UserID      uint64            `json:"user_id"`
	EventName   string            `json:"event_name" binding:"required"`
	LessonID    string            `json:"lesson_id,omitempty"`
	DurationSec int               `json:"duration_sec,omitempty"`
	Props       map[string]string `json:"props,omitempty"`
	OccurredAt  string            `json:"occurred_at,omitempty"`
	ReceivedAt  time.Time         `json:"received_at"`
}

// CostStats tracks per-user AI/TTS/pronunciation API usage and estimated RMB cost.
type CostStats struct {
	TTSCalls           int     `json:"tts_calls"`
	PronunciationCalls int     `json:"pronunciation_calls"`
	LLMCalls           int     `json:"llm_calls"`
	EstimatedCostRMB   float64 `json:"estimated_cost_rmb"`
}

type Service struct {
	mu           sync.Mutex
	events       []Event
	costsByUser  map[uint64]*CostStats
	slowRequests int
	errorCount   int
}

func NewService() *Service {
	return &Service{
		events:      make([]Event, 0, 256),
		costsByUser: make(map[uint64]*CostStats),
	}
}

func sanitizeProps(props map[string]string) map[string]string {
	if len(props) == 0 {
		return nil
	}
	clean := make(map[string]string, len(props))
	for k, v := range props {
		lk := strings.ToLower(strings.TrimSpace(k))
		if lk == "audio" || lk == "raw_audio" || lk == "phone" || lk == "address" || lk == "password" {
			continue
		}
		clean[k] = v
	}
	return clean
}

func (s *Service) RecordEvent(userID uint64, ev Event) {
	ev.UserID = userID
	ev.Props = sanitizeProps(ev.Props)
	ev.ReceivedAt = time.Now().UTC()
	s.mu.Lock()
	defer s.mu.Unlock()
	if len(s.events) >= 1000 {
		s.events = s.events[1:]
	}
	s.events = append(s.events, ev)
}

func (s *Service) RecordAICall(userID uint64, kind string) {
	s.mu.Lock()
	defer s.mu.Unlock()
	cs, ok := s.costsByUser[userID]
	if !ok {
		cs = &CostStats{}
		s.costsByUser[userID] = cs
	}
	switch kind {
	case "tts":
		cs.TTSCalls++
		cs.EstimatedCostRMB += 0.002
	case "pronunciation":
		cs.PronunciationCalls++
		cs.EstimatedCostRMB += 0.005
	case "llm":
		cs.LLMCalls++
		cs.EstimatedCostRMB += 0.008
	}
}

func (s *Service) RecordRequestTelemetry(latency time.Duration, status int) {
	s.mu.Lock()
	defer s.mu.Unlock()
	if latency > 500*time.Millisecond {
		s.slowRequests++
	}
	if status >= 500 {
		s.errorCount++
	}
}

func (s *Service) ClearUser(userID uint64) {
	s.mu.Lock()
	defer s.mu.Unlock()
	delete(s.costsByUser, userID)
	filtered := s.events[:0]
	for _, ev := range s.events {
		if ev.UserID != userID {
			filtered = append(filtered, ev)
		}
	}
	s.events = filtered
}

func (s *Service) GetUserReport(userID uint64) (CostStats, int, int, int) {
	s.mu.Lock()
	defer s.mu.Unlock()
	cs := CostStats{}
	if existing, ok := s.costsByUser[userID]; ok {
		cs = *existing
	}
	userEvents := 0
	for _, ev := range s.events {
		if ev.UserID == userID {
			userEvents++
		}
	}
	return cs, userEvents, s.slowRequests, s.errorCount
}

type Handler struct {
	service *Service
}

func NewHandler(service *Service) *Handler {
	return &Handler{service: service}
}

// TrackEvent handles POST /api/v1/analytics/event.
func (h *Handler) TrackEvent(c *gin.Context) {
	var req Event
	if err := c.ShouldBindJSON(&req); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": "invalid_analytics_event"})
		return
	}
	var uid uint64
	if rawUID, ok := c.Get(auth.ContextUserIDKey); ok {
		uid, _ = rawUID.(uint64)
	}
	h.service.RecordEvent(uid, req)
	c.JSON(http.StatusOK, gin.H{"status": "recorded"})
}

// CostReport handles GET /api/v1/analytics/cost-report.
func (h *Handler) CostReport(c *gin.Context) {
	var uid uint64
	if rawUID, ok := c.Get(auth.ContextUserIDKey); ok {
		uid, _ = rawUID.(uint64)
	}
	cs, evCount, slowReqs, errs := h.service.GetUserReport(uid)
	c.JSON(http.StatusOK, gin.H{
		"user_id":       uid,
		"cost":          cs,
		"event_count":   evCount,
		"slow_requests": slowReqs,
		"server_errors": errs,
	})
}
