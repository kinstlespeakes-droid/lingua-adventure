package auth

import (
	"errors"
	"net/http"

	"github.com/gin-gonic/gin"
)

// Handler exposes HTTP endpoints for authentication.
type Handler struct {
	service *Service
}

func NewHandler(service *Service) *Handler {
	return &Handler{service: service}
}

// Login handles POST /api/v1/auth/login.
func (h *Handler) Login(c *gin.Context) {
	var req LoginRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": "invalid_request"})
		return
	}

	resp, err := h.service.Login(c.Request.Context(), req.Phone, req.Code)
	if err != nil {
		switch {
		case errors.Is(err, ErrInvalidPhone):
			c.JSON(http.StatusBadRequest, gin.H{"error": "invalid_phone"})
		case errors.Is(err, ErrInvalidCode):
			c.JSON(http.StatusUnauthorized, gin.H{"error": "invalid_verification_code"})
		default:
			c.JSON(http.StatusInternalServerError, gin.H{"error": "login_failed"})
		}
		return
	}

	c.JSON(http.StatusOK, resp)
}

// GetStars handles GET /api/v1/user/stars.
func (h *Handler) GetStars(c *gin.Context) {
	rawUID, exists := c.Get(ContextUserIDKey)
	if !exists {
		c.JSON(http.StatusUnauthorized, gin.H{"error": "unauthorized"})
		return
	}
	uid, _ := rawUID.(uint64)
	stars, err := h.service.users.GetStars(c.Request.Context(), uid)
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "failed_to_get_stars"})
		return
	}
	c.JSON(http.StatusOK, gin.H{"stars": stars})
}

// UpdateStars handles POST /api/v1/user/stars.
func (h *Handler) UpdateStars(c *gin.Context) {
	rawUID, exists := c.Get(ContextUserIDKey)
	if !exists {
		c.JSON(http.StatusUnauthorized, gin.H{"error": "unauthorized"})
		return
	}
	uid, _ := rawUID.(uint64)
	var req struct {
		Stars int `json:"stars" binding:"min=0"`
	}
	if err := c.ShouldBindJSON(&req); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": "invalid_stars_payload"})
		return
	}
	saved, err := h.service.users.SaveStars(c.Request.Context(), uid, req.Stars)
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "failed_to_save_stars"})
		return
	}
	c.JSON(http.StatusOK, gin.H{"stars": saved})
}
