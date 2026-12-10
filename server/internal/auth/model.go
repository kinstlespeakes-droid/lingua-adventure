package auth

import "time"

// User maps to the `users` table in PostgreSQL.
type User struct {
	ID        uint64    `gorm:"primaryKey;autoIncrement" json:"id"`
	Phone     string    `gorm:"size:20;uniqueIndex;not null" json:"phone"`
	Nickname  string    `gorm:"size:64;not null" json:"nickname"`
	Stars     int       `gorm:"not null;default:15" json:"stars"`
	CreatedAt time.Time `gorm:"autoCreateTime" json:"created_at"`
}

func (User) TableName() string {
	return "users"
}

// LoginRequest represents POST /api/v1/auth/login payload.
type LoginRequest struct {
	Phone string `json:"phone" binding:"required"`
	Code  string `json:"code" binding:"required"`
}

// LoginResponse represents POST /api/v1/auth/login response payload.
type LoginResponse struct {
	Token     string `json:"token"`
	ExpiresAt int64  `json:"expires_at"`
	User      User   `json:"user"`
}
