package asr

import (
	"io"
	"net/http"
	"strings"

	"github.com/gin-gonic/gin"
)

type Handler struct {
	svc *Service
}

func NewHandler(svc *Service) *Handler {
	return &Handler{svc: svc}
}

func (h *Handler) Recognize(c *gin.Context) {
	var req RecognizeRequest
	var rawAudio []byte

	contentType := c.GetHeader("Content-Type")
	if strings.Contains(contentType, "multipart/form-data") {
		req.LessonID = c.PostForm("lesson_id")
		req.Language = c.PostForm("language")
		if hints := strings.TrimSpace(c.PostForm("hint_phrases")); hints != "" {
			for _, part := range strings.Split(hints, "|") {
				if p := strings.TrimSpace(part); p != "" {
					req.HintPhrases = append(req.HintPhrases, p)
				}
			}
		}
		if file, _, err := c.Request.FormFile("audio"); err == nil {
			defer file.Close()
			rawAudio, _ = io.ReadAll(io.LimitReader(file, 4<<20))
		}
	} else {
		if err := c.ShouldBindJSON(&req); err != nil {
			c.JSON(http.StatusBadRequest, gin.H{"error": "invalid asr request"})
			return
		}
	}

	resp := h.svc.Recognize(c.Request.Context(), req, rawAudio)
	c.JSON(http.StatusOK, resp)
}
