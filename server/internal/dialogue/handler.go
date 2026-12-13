package dialogue

import (
	"encoding/json"
	"fmt"
	"net/http"
	"strings"

	"lingua_adventure/server/internal/auth"

	"github.com/gin-gonic/gin"
)

type Handler struct {
	service *Service
}

func NewHandler(service *Service) *Handler {
	return &Handler{service: service}
}

// Chat handles POST /api/v1/dialogue/chat supporting both JSON and SSE chunk streaming.
func (h *Handler) Chat(c *gin.Context) {
	var req ChatRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": "invalid_dialogue_request"})
		return
	}

	var uid uint64
	if rawUID, ok := c.Get(auth.ContextUserIDKey); ok {
		uid, _ = rawUID.(uint64)
	}
	resp := h.service.ReplyForUser(c.Request.Context(), uid, req)

	accept := c.GetHeader("Accept")
	if strings.Contains(accept, "text/event-stream") || c.Query("stream") == "true" {
		c.Header("Content-Type", "text/event-stream")
		c.Header("Cache-Control", "no-cache")
		c.Header("Connection", "keep-alive")
		payload, _ := json.Marshal(resp)
		_, _ = fmt.Fprintf(c.Writer, "data: %s\n\ndata: [DONE]\n\n", string(payload))
		c.Writer.Flush()
		return
	}

	c.JSON(http.StatusOK, resp)
}

// GetLogs handles GET /api/v1/dialogue/logs returning desensitized dialogue logs for Parent Report.
func (h *Handler) GetLogs(c *gin.Context) {
	var uid uint64
	if rawUID, ok := c.Get(auth.ContextUserIDKey); ok {
		uid, _ = rawUID.(uint64)
	}
	c.JSON(http.StatusOK, gin.H{"logs": h.service.GetLogs(uid)})
}
