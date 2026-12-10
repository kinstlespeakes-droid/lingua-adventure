package tts

import (
	"net/http"

	"github.com/gin-gonic/gin"
)

type Handler struct {
	service *Service
}

func NewHandler(service *Service) *Handler {
	return &Handler{service: service}
}

// Speak handles POST /api/v1/tts/speak returning character-locked voice_id and playable audio URL.
func (h *Handler) Speak(c *gin.Context) {
	var req SpeakRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": "invalid_tts_request"})
		return
	}
	c.JSON(http.StatusOK, h.service.Synthesize(c.Request.Context(), req))
}
