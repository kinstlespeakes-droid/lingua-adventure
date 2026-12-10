package auth

import (
	"context"
	"errors"
	"fmt"
	"strings"
	"time"

	"github.com/golang-jwt/jwt/v5"
	"github.com/redis/go-redis/v9"
	"gorm.io/gorm"
)

var (
	ErrInvalidCode   = errors.New("invalid verification code")
	ErrInvalidPhone  = errors.New("invalid phone number")
	ErrInvalidToken  = errors.New("invalid or expired token")
	ErrMissingSecret = errors.New("jwt secret is not configured")
)

const defaultTestVerifyCode = "123456"

// Claims stores custom JWT payload fields for authenticated users.
type Claims struct {
	UserID uint64 `json:"user_id"`
	Phone  string `json:"phone"`
	jwt.RegisteredClaims
}

// UserRepository defines persistence operations for users.
type UserRepository interface {
	FindOrCreateByPhone(ctx context.Context, phone string) (User, error)
	GetStars(ctx context.Context, userID uint64) (int, error)
	SaveStars(ctx context.Context, userID uint64, stars int) (int, error)
}

// TokenStore defines Redis-backed token session storage.
type TokenStore interface {
	SaveToken(ctx context.Context, userID uint64, token string, ttl time.Duration) error
	GetToken(ctx context.Context, userID uint64) (string, error)
}

// GormUserRepository implements UserRepository backed by PostgreSQL via Gorm.
type GormUserRepository struct {
	db *gorm.DB
}

func NewGormUserRepository(db *gorm.DB) *GormUserRepository {
	return &GormUserRepository{db: db}
}

func (r *GormUserRepository) FindOrCreateByPhone(ctx context.Context, phone string) (User, error) {
	var user User
	err := r.db.WithContext(ctx).Where("phone = ?", phone).First(&user).Error
	if err == nil {
		return user, nil
	}
	if !errors.Is(err, gorm.ErrRecordNotFound) {
		return User{}, err
	}

	suffix := phone
	if len(phone) >= 4 {
		suffix = phone[len(phone)-4:]
	}
	user = User{
		Phone:    phone,
		Nickname: "Explorer_" + suffix,
		Stars:    15,
	}
	if err := r.db.WithContext(ctx).Create(&user).Error; err != nil {
		return User{}, err
	}
	return user, nil
}

func (r *GormUserRepository) GetStars(ctx context.Context, userID uint64) (int, error) {
	var user User
	if err := r.db.WithContext(ctx).Select("stars").Where("id = ?", userID).First(&user).Error; err != nil {
		return 15, err
	}
	return user.Stars, nil
}

func (r *GormUserRepository) SaveStars(ctx context.Context, userID uint64, stars int) (int, error) {
	if err := r.db.WithContext(ctx).Model(&User{}).Where("id = ?", userID).Update("stars", stars).Error; err != nil {
		return 0, err
	}
	return stars, nil
}

// RedisTokenStore implements TokenStore using Redis 7.
type RedisTokenStore struct {
	client *redis.Client
}

func NewRedisTokenStore(client *redis.Client) *RedisTokenStore {
	return &RedisTokenStore{client: client}
}

func tokenRedisKey(userID uint64) string {
	return fmt.Sprintf("auth:token:%d", userID)
}

func (s *RedisTokenStore) SaveToken(ctx context.Context, userID uint64, token string, ttl time.Duration) error {
	return s.client.Set(ctx, tokenRedisKey(userID), token, ttl).Err()
}

func (s *RedisTokenStore) GetToken(ctx context.Context, userID uint64) (string, error) {
	return s.client.Get(ctx, tokenRedisKey(userID)).Result()
}

// Service handles phone+code login and JWT validation.
type Service struct {
	users      UserRepository
	tokens     TokenStore
	jwtSecret  string
	expireSpan time.Duration
}

func NewService(users UserRepository, tokens TokenStore, jwtSecret string, expireHours int) *Service {
	if expireHours <= 0 {
		expireHours = 168 // 7 days
	}
	return &Service{
		users:      users,
		tokens:     tokens,
		jwtSecret:  jwtSecret,
		expireSpan: time.Duration(expireHours) * time.Hour,
	}
}

// Login validates the phone and verification code, upserts the user, issues a 7-day JWT, and stores it in Redis.
func (s *Service) Login(ctx context.Context, phone, code string) (LoginResponse, error) {
	if strings.TrimSpace(s.jwtSecret) == "" {
		return LoginResponse{}, ErrMissingSecret
	}
	cleanPhone := strings.TrimSpace(phone)
	if len(cleanPhone) < 6 || len(cleanPhone) > 20 {
		return LoginResponse{}, ErrInvalidPhone
	}
	// TODO(sprint2): integrate real SMS gateway for dynamic OTP verification.
	if strings.TrimSpace(code) != defaultTestVerifyCode {
		return LoginResponse{}, ErrInvalidCode
	}

	user, err := s.users.FindOrCreateByPhone(ctx, cleanPhone)
	if err != nil {
		return LoginResponse{}, fmt.Errorf("upsert user: %w", err)
	}

	now := time.Now().UTC()
	expiresAt := now.Add(s.expireSpan)
	claims := Claims{
		UserID: user.ID,
		Phone:  user.Phone,
		RegisteredClaims: jwt.RegisteredClaims{
			Subject:   fmt.Sprintf("%d", user.ID),
			IssuedAt:  jwt.NewNumericDate(now),
			ExpiresAt: jwt.NewNumericDate(expiresAt),
		},
	}
	token := jwt.NewWithClaims(jwt.SigningMethodHS256, claims)
	signed, err := token.SignedString([]byte(s.jwtSecret))
	if err != nil {
		return LoginResponse{}, fmt.Errorf("sign jwt: %w", err)
	}

	if err := s.tokens.SaveToken(ctx, user.ID, signed, s.expireSpan); err != nil {
		return LoginResponse{}, fmt.Errorf("store token in redis: %w", err)
	}

	return LoginResponse{
		Token:     signed,
		ExpiresAt: expiresAt.Unix(),
		User:      user,
	}, nil
}

// VerifyToken parses and validates the JWT signature, expiry, and Redis session presence.
func (s *Service) VerifyToken(ctx context.Context, tokenStr string) (*Claims, error) {
	if strings.TrimSpace(s.jwtSecret) == "" {
		return nil, ErrMissingSecret
	}
	parsed, err := jwt.ParseWithClaims(tokenStr, &Claims{}, func(t *jwt.Token) (interface{}, error) {
		if _, ok := t.Method.(*jwt.SigningMethodHMAC); !ok {
			return nil, ErrInvalidToken
		}
		return []byte(s.jwtSecret), nil
	})
	if err != nil || !parsed.Valid {
		return nil, ErrInvalidToken
	}

	claims, ok := parsed.Claims.(*Claims)
	if !ok {
		return nil, ErrInvalidToken
	}

	stored, err := s.tokens.GetToken(ctx, claims.UserID)
	if err != nil || stored != tokenStr {
		return nil, ErrInvalidToken
	}

	return claims, nil
}
