package pronunciation

import (
	"io"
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

type jsonScoreRequest struct {
	Word  string `json:"word" binding:"required"`
	Audio string `json:"audio"`
}

// Score handles POST /api/v1/pronunciation/score for both JSON and multipart/form-data.
func (h *Handler) Score(c *gin.Context) {
	contentType := c.GetHeader("Content-Type")
	if strings.HasPrefix(contentType, "multipart/form-data") {
		word := strings.TrimSpace(c.PostForm("word"))
		if word == "" {
			c.JSON(http.StatusBadRequest, gin.H{"error": "word_required"})
			return
		}
		var audioBytes []byte
		fileHeader, err := c.FormFile("audio")
		if err == nil && fileHeader != nil {
			f, openErr := fileHeader.Open()
			if openErr == nil {
				defer f.Close()
				audioBytes, _ = io.ReadAll(io.LimitReader(f, 5*1024*1024))
			}
		} else {
			audioBytes = DecodeBase64Audio(c.PostForm("audio"))
		}
		c.JSON(http.StatusOK, h.service.Score(c.Request.Context(), word, audioBytes))
		return
	}

	var req jsonScoreRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": "invalid_pronunciation_request"})
		return
	}
	audioBytes := DecodeBase64Audio(req.Audio)
	c.JSON(http.StatusOK, h.service.Score(c.Request.Context(), req.Word, audioBytes))
}
