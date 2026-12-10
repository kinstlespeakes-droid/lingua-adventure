package dialogue

import (
	"encoding/json"
	"fmt"
	"net/http"
	"strings"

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

	resp := h.service.Reply(c.Request.Context(), req)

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
