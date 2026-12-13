package syncsvc

import (
	"log"
	"net/http"
	"sync"
	"time"

	"lingua_adventure/server/internal/auth"

	"github.com/gin-gonic/gin"
)

// LedgerEntry mirrors client StarLedgerEntry for dedupKey-safe cloud merge.
type LedgerEntry struct {
	DedupKey  string `json:"dedup_key"`
	Date      string `json:"date"`
	Source    string `json:"source"`
	Delta     int    `json:"delta"`
	Balance   int    `json:"balance"`
	CreatedAt string `json:"created_at"`
}

// ChildSyncProfile stores cloud truth for child subaccount, age group, consent, stars ledger, and album/wrongbook.
type ChildSyncProfile struct {
	UserID        uint64        `json:"user_id"`
	ChildNickname string        `json:"child_nickname"`
	AgeGroup      string        `json:"age_group"` // "6-8" or "9-12"
	ConsentGiven  bool          `json:"consent_given"`
	ConsentAt     string        `json:"consent_at,omitempty"`
	Stars         int           `json:"stars"`
	Ledger        []LedgerEntry `json:"ledger"`
	AlbumJSON     string        `json:"album_json,omitempty"`
	WrongBookJSON string        `json:"wrong_book_json,omitempty"`
	UpdatedAt     time.Time     `json:"updated_at"`
}

type Service struct {
	mu       sync.RWMutex
	profiles map[uint64]ChildSyncProfile
	delLogs  []string
}

func NewService() *Service {
	return &Service{
		profiles: make(map[uint64]ChildSyncProfile),
		delLogs:  make([]string, 0),
	}
}

func (s *Service) GetProfile(userID uint64) ChildSyncProfile {
	s.mu.RLock()
	defer s.mu.RUnlock()
	if p, ok := s.profiles[userID]; ok {
		return p
	}
	return ChildSyncProfile{
		UserID:        userID,
		ChildNickname: "小朋友",
		AgeGroup:      "6-8",
		ConsentGiven:  false,
		Stars:         27,
		Ledger:        []LedgerEntry{},
		UpdatedAt:     time.Now().UTC(),
	}
}

// MergeAndSave treats cloud as source of truth while merging star ledger entries by dedup_key.
func (s *Service) MergeAndSave(userID uint64, incoming ChildSyncProfile) ChildSyncProfile {
	s.mu.Lock()
	defer s.mu.Unlock()
	existing, exists := s.profiles[userID]
	if !exists {
		existing = ChildSyncProfile{
			UserID:        userID,
			ChildNickname: "小朋友",
			AgeGroup:      "6-8",
			Stars:         incoming.Stars,
			Ledger:        []LedgerEntry{},
		}
	}

	if incoming.ChildNickname != "" {
		existing.ChildNickname = incoming.ChildNickname
	}
	if incoming.AgeGroup == "6-8" || incoming.AgeGroup == "9-12" {
		existing.AgeGroup = incoming.AgeGroup
	}
	if incoming.ConsentGiven {
		existing.ConsentGiven = true
		if incoming.ConsentAt != "" {
			existing.ConsentAt = incoming.ConsentAt
		}
	}
	if incoming.AlbumJSON != "" {
		existing.AlbumJSON = incoming.AlbumJSON
	}
	if incoming.WrongBookJSON != "" {
		existing.WrongBookJSON = incoming.WrongBookJSON
	}

	seen := make(map[string]bool, len(existing.Ledger))
	merged := make([]LedgerEntry, 0, len(existing.Ledger)+len(incoming.Ledger))
	for _, e := range existing.Ledger {
		if e.DedupKey != "" {
			seen[e.DedupKey] = true
		}
		merged = append(merged, e)
	}
	for _, e := range incoming.Ledger {
		if e.DedupKey != "" && seen[e.DedupKey] {
			continue
		}
		if e.DedupKey != "" {
			seen[e.DedupKey] = true
		}
		merged = append(merged, e)
	}
	existing.Ledger = merged
	if incoming.Stars > existing.Stars || !exists {
		existing.Stars = incoming.Stars
	}
	existing.UpdatedAt = time.Now().UTC()
	s.profiles[userID] = existing
	return existing
}

func (s *Service) DeleteChildData(userID uint64) {
	s.mu.Lock()
	defer s.mu.Unlock()
	delete(s.profiles, userID)
	msg := time.Now().UTC().Format(time.RFC3339) + " deleted child data for user"
	s.delLogs = append(s.delLogs, msg)
	log.Printf("[PRIVACY] %s (%d)", msg, userID)
}

type Handler struct {
	service    *Service
	onDeleteFn func(userID uint64)
}

func NewHandler(service *Service, onDeleteFn func(userID uint64)) *Handler {
	return &Handler{service: service, onDeleteFn: onDeleteFn}
}

// GetProfile handles GET /api/v1/sync/profile.
func (h *Handler) GetProfile(c *gin.Context) {
	rawUID, _ := c.Get(auth.ContextUserIDKey)
	uid, _ := rawUID.(uint64)
	c.JSON(http.StatusOK, h.service.GetProfile(uid))
}

// PutProfile handles PUT /api/v1/sync/profile.
func (h *Handler) PutProfile(c *gin.Context) {
	rawUID, _ := c.Get(auth.ContextUserIDKey)
	uid, _ := rawUID.(uint64)
	var req ChildSyncProfile
	if err := c.ShouldBindJSON(&req); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": "invalid_sync_payload"})
		return
	}
	saved := h.service.MergeAndSave(uid, req)
	c.JSON(http.StatusOK, saved)
}

// DeleteChildData handles DELETE /api/v1/user/child-data for one-click privacy deletion.
func (h *Handler) DeleteChildData(c *gin.Context) {
	rawUID, _ := c.Get(auth.ContextUserIDKey)
	uid, _ := rawUID.(uint64)
	h.service.DeleteChildData(uid)
	if h.onDeleteFn != nil {
		h.onDeleteFn(uid)
	}
	c.JSON(http.StatusOK, gin.H{"status": "deleted"})
}
