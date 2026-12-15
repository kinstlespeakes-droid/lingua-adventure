package main

import (
	"context"
	"errors"
	"fmt"
	"log"
	"net/http"
	"strings"
	"sync"
	"time"

	"lingua_adventure/server/internal/analytics"
	"lingua_adventure/server/internal/asr"
	"lingua_adventure/server/internal/auth"
	"lingua_adventure/server/internal/common"
	"lingua_adventure/server/internal/course"
	"lingua_adventure/server/internal/dialogue"
	"lingua_adventure/server/internal/pronunciation"
	syncsvc "lingua_adventure/server/internal/sync"
	"lingua_adventure/server/internal/tts"

	"github.com/gin-gonic/gin"
	"github.com/redis/go-redis/v9"
	"gorm.io/driver/postgres"
	"gorm.io/gorm"
)

func main() {
	cfg := common.LoadConfig()

	ossClient := common.NewOSSClient(common.OSSConfig{
		Endpoint:        cfg.OSSEndpoint,
		Bucket:          cfg.OSSBucket,
		CDNDomain:       cfg.OSSCDNDomain,
		AccessKeyID:     cfg.OSSAccessKeyID,
		AccessKeySecret: cfg.OSSAccessKeySecret,
		FallbackHLSURL:  cfg.FallbackHLSURL,
	})

	var (
		userRepo   auth.UserRepository
		tokenStore auth.TokenStore
		courseRepo course.Repository
		useMemory  = cfg.UseInMemory
	)

	if !useMemory {
		db, rdb, err := initExternalInfra(cfg, ossClient)
		if err != nil {
			log.Printf("[WARN] external Postgres/Redis unavailable (%v); falling back to in-memory stores", err)
			useMemory = true
		} else {
			userRepo = auth.NewGormUserRepository(db)
			tokenStore = auth.NewRedisTokenStore(rdb)
			courseRepo = course.NewGormRepository(db)
		}
	}

	jwtSecret := cfg.JWTSecret
	if useMemory {
		log.Println("[INFO] running in-memory local preview mode (L1_01 & L1_02 seeded)")
		if strings.TrimSpace(jwtSecret) == "" {
			// TODO(sprint3): require explicit JWT_SECRET outside local in-memory preview mode.
			jwtSecret = "lingua_local_in_memory_dev_secret"
		}
		seeds, err := course.DefaultSeedLessons(ossClient)
		if err != nil {
			log.Fatalf("build seed lessons: %v", err)
		}
		userRepo = newInMemoryUserRepo()
		tokenStore = newInMemoryTokenStore()
		courseRepo = newInMemoryCourseRepo(seeds)
	} else if strings.TrimSpace(jwtSecret) == "" {
		log.Fatal("JWT_SECRET must be set in environment or .env")
	}

	authService := auth.NewService(userRepo, tokenStore, jwtSecret, cfg.JWTExpireHours)
	authHandler := auth.NewHandler(authService)
	courseHandler := course.NewHandler(courseRepo, ossClient)
	dialogueSvc, err := dialogue.NewService()
	if err != nil {
		log.Fatalf("init dialogue service: %v", err)
	}
	dialogueHandler := dialogue.NewHandler(dialogueSvc)
	pronunciationHandler := pronunciation.NewHandler(pronunciation.NewService())
	ttsHandler := tts.NewHandler(tts.NewService("http://localhost:" + cfg.ServerPort))

	r := NewRouter(authService, authHandler, courseHandler, dialogueHandler, pronunciationHandler, ttsHandler, cfg.CORSAllowOrigins)
	analyticsSvc := analytics.NewService()
	syncSvc := syncsvc.NewService()
	MountSprint6Routes(r, authService, analyticsSvc, syncSvc, dialogueSvc, dialogueHandler)
	log.Printf("lingua_adventure server listening on :%s", cfg.ServerPort)
	if err := r.Run(":" + cfg.ServerPort); err != nil {
		log.Fatalf("run http server: %v", err)
	}
}

func initExternalInfra(cfg common.Config, ossClient *common.OSSClient) (*gorm.DB, *redis.Client, error) {
	if strings.TrimSpace(cfg.PostgresDSN) == "" {
		return nil, nil, errors.New("POSTGRES_DSN is empty")
	}
	db, err := gorm.Open(postgres.Open(cfg.PostgresDSN), &gorm.Config{})
	if err != nil {
		return nil, nil, fmt.Errorf("connect postgres: %w", err)
	}
	if err := db.AutoMigrate(&auth.User{}, &course.Lesson{}, &course.LessonProgress{}); err != nil {
		return nil, nil, fmt.Errorf("auto migrate: %w", err)
	}

	rdb := redis.NewClient(&redis.Options{
		Addr:     cfg.RedisAddr,
		Password: cfg.RedisPassword,
		DB:       cfg.RedisDB,
	})
	ctx, cancel := context.WithTimeout(context.Background(), 3*time.Second)
	defer cancel()
	if err := rdb.Ping(ctx).Err(); err != nil {
		return nil, nil, fmt.Errorf("connect redis: %w", err)
	}

	if err := course.SeedLessons(context.Background(), db, ossClient); err != nil {
		return nil, nil, fmt.Errorf("seed lessons: %w", err)
	}
	return db, rdb, nil
}

// CORSMiddleware allows cross-origin requests from configured origins (default "*").
func CORSMiddleware(allowOrigins string) gin.HandlerFunc {
	if strings.TrimSpace(allowOrigins) == "" {
		allowOrigins = "*"
	}
	allowed := strings.Split(allowOrigins, ",")
	for i := range allowed {
		allowed[i] = strings.TrimSpace(allowed[i])
	}

	return func(c *gin.Context) {
		origin := c.GetHeader("Origin")
		allowOriginHeader := "*"
		if allowOrigins != "*" {
			allowOriginHeader = ""
			for _, candidate := range allowed {
				if candidate == origin {
					allowOriginHeader = origin
					break
				}
			}
		}

		if allowOriginHeader != "" {
			c.Header("Access-Control-Allow-Origin", allowOriginHeader)
			c.Header("Vary", "Origin")
			c.Header("Access-Control-Allow-Headers", "Authorization, Content-Type, Range")
			c.Header("Access-Control-Expose-Headers", "Content-Length, Content-Range, Accept-Ranges")
			c.Header("Access-Control-Allow-Methods", "GET, POST, PUT, DELETE, HEAD, OPTIONS")
		}

		if c.Request.Method == http.MethodOptions {
			c.AbortWithStatus(http.StatusNoContent)
			return
		}
		c.Next()
	}
}

// NewRouter builds the Gin engine with CORS, health, auth, and protected course routes.
func NewRouter(
	authService *auth.Service,
	authHandler *auth.Handler,
	courseHandler *course.Handler,
	dialogueHandler *dialogue.Handler,
	pronunciationHandler *pronunciation.Handler,
	ttsHandler *tts.Handler,
	corsAllowOrigins string,
) *gin.Engine {
	r := gin.Default()
	r.Use(CORSMiddleware(corsAllowOrigins))
	r.Static("/static", "./static")

	r.GET("/health", func(c *gin.Context) {
		c.JSON(http.StatusOK, gin.H{"status": "ok"})
	})

	v1 := r.Group("/api/v1")
	{
		v1.POST("/auth/login", authHandler.Login)

		protected := v1.Group("")
		protected.Use(auth.JWTMiddleware(authService))
		{
			protected.GET("/courses/levels", courseHandler.ListLevels)
			protected.GET("/lessons/:id", courseHandler.GetLessonDetail)
			protected.POST("/lessons/:id/progress", courseHandler.UpdateProgress)
			protected.POST("/speech/score", courseHandler.ScoreSpeech)
			protected.POST("/dialogue/chat", dialogueHandler.Chat)
			protected.POST("/asr/recognize", asr.NewHandler(asr.NewService()).Recognize)
			protected.POST("/pronunciation/score", pronunciationHandler.Score)
			protected.POST("/tts/speak", ttsHandler.Speak)
			protected.GET("/user/stars", authHandler.GetStars)
			protected.POST("/user/stars", authHandler.UpdateStars)
		}
	}

	return r
}

// MountSprint6Routes attaches analytics, cost telemetry, dialogue logs, cloud sync, and privacy deletion routes.
func MountSprint6Routes(
	r *gin.Engine,
	authService *auth.Service,
	analyticsSvc *analytics.Service,
	syncSvc *syncsvc.Service,
	dialogueSvc *dialogue.Service,
	dialogueHandler *dialogue.Handler,
) {
	analyticsHandler := analytics.NewHandler(analyticsSvc)
	syncHandler := syncsvc.NewHandler(syncSvc, func(uid uint64) {
		dialogueSvc.ClearUserLogs(uid)
		analyticsSvc.ClearUser(uid)
	})

	r.Use(func(c *gin.Context) {
		start := time.Now()
		c.Next()
		latency := time.Since(start)
		status := c.Writer.Status()
		analyticsSvc.RecordRequestTelemetry(latency, status)
		if latency > 500*time.Millisecond {
			log.Printf("[SLOW_API] %s %s took %v (status=%d)", c.Request.Method, c.Request.URL.Path, latency, status)
		}
		if status >= 500 {
			log.Printf("[ERROR_API] %s %s status=%d", c.Request.Method, c.Request.URL.Path, status)
		}
		if rawUID, ok := c.Get(auth.ContextUserIDKey); ok {
			uid, _ := rawUID.(uint64)
			switch c.FullPath() {
			case "/api/v1/tts/speak":
				analyticsSvc.RecordAICall(uid, "tts")
			case "/api/v1/pronunciation/score":
				analyticsSvc.RecordAICall(uid, "pronunciation")
			case "/api/v1/dialogue/chat":
				analyticsSvc.RecordAICall(uid, "llm")
			}
		}
	})

	protected := r.Group("/api/v1")
	protected.Use(auth.JWTMiddleware(authService))
	{
		protected.POST("/analytics/event", analyticsHandler.TrackEvent)
		protected.GET("/analytics/cost-report", analyticsHandler.CostReport)
		protected.GET("/dialogue/logs", dialogueHandler.GetLogs)
		protected.GET("/sync/profile", syncHandler.GetProfile)
		protected.PUT("/sync/profile", syncHandler.PutProfile)
		protected.DELETE("/user/child-data", syncHandler.DeleteChildData)
	}
}

// --- Thread-safe In-Memory Fallback Stores for Docker-free Local Preview ---

type inMemoryUserRepo struct {
	mu    sync.RWMutex
	users map[string]auth.User
}

func newInMemoryUserRepo() *inMemoryUserRepo {
	return &inMemoryUserRepo{users: make(map[string]auth.User)}
}

func (m *inMemoryUserRepo) FindOrCreateByPhone(_ context.Context, phone string) (auth.User, error) {
	m.mu.Lock()
	defer m.mu.Unlock()
	if u, ok := m.users[phone]; ok {
		return u, nil
	}
	suffix := phone
	if len(phone) >= 4 {
		suffix = phone[len(phone)-4:]
	}
	u := auth.User{
		ID:        uint64(len(m.users) + 1),
		Phone:     phone,
		Nickname:  "Explorer_" + suffix,
		Stars:     15,
		CreatedAt: time.Now().UTC(),
	}
	m.users[phone] = u
	return u, nil
}

func (m *inMemoryUserRepo) GetStars(_ context.Context, userID uint64) (int, error) {
	m.mu.RLock()
	defer m.mu.RUnlock()
	for _, u := range m.users {
		if u.ID == userID {
			return u.Stars, nil
		}
	}
	return 15, nil
}

func (m *inMemoryUserRepo) SaveStars(_ context.Context, userID uint64, stars int) (int, error) {
	m.mu.Lock()
	defer m.mu.Unlock()
	for phone, u := range m.users {
		if u.ID == userID {
			u.Stars = stars
			m.users[phone] = u
			return u.Stars, nil
		}
	}
	return stars, nil
}

type inMemoryTokenStore struct {
	mu     sync.RWMutex
	tokens map[uint64]string
}

func newInMemoryTokenStore() *inMemoryTokenStore {
	return &inMemoryTokenStore{tokens: make(map[uint64]string)}
}

func (m *inMemoryTokenStore) SaveToken(_ context.Context, userID uint64, token string, _ time.Duration) error {
	m.mu.Lock()
	defer m.mu.Unlock()
	m.tokens[userID] = token
	return nil
}

func (m *inMemoryTokenStore) GetToken(_ context.Context, userID uint64) (string, error) {
	m.mu.RLock()
	defer m.mu.RUnlock()
	t, ok := m.tokens[userID]
	if !ok {
		return "", errors.New("missing token")
	}
	return t, nil
}

type inMemoryCourseRepo struct {
	mu       sync.RWMutex
	lessons  []course.Lesson
	progress map[string]course.LessonProgress
}

func newInMemoryCourseRepo(lessons []course.Lesson) *inMemoryCourseRepo {
	return &inMemoryCourseRepo{
		lessons:  lessons,
		progress: make(map[string]course.LessonProgress),
	}
}

func (m *inMemoryCourseRepo) ListLessons(_ context.Context) ([]course.Lesson, error) {
	m.mu.RLock()
	defer m.mu.RUnlock()
	out := make([]course.Lesson, len(m.lessons))
	copy(out, m.lessons)
	return out, nil
}

func (m *inMemoryCourseRepo) GetLessonByID(_ context.Context, id string) (course.Lesson, error) {
	m.mu.RLock()
	defer m.mu.RUnlock()
	for _, l := range m.lessons {
		if l.ID == id {
			return l, nil
		}
	}
	return course.Lesson{}, course.ErrLessonNotFound
}

func (m *inMemoryCourseRepo) GetLessonProgress(_ context.Context, userID uint64, lessonID string) (*course.LessonProgress, error) {
	m.mu.RLock()
	defer m.mu.RUnlock()
	p, ok := m.progress[fmt.Sprintf("%d:%s", userID, lessonID)]
	if !ok {
		return nil, nil
	}
	return &p, nil
}

func (m *inMemoryCourseRepo) UpsertLessonProgress(_ context.Context, p course.LessonProgress) (course.LessonProgress, error) {
	m.mu.Lock()
	defer m.mu.Unlock()
	p.UpdatedAt = time.Now().UTC()
	m.progress[fmt.Sprintf("%d:%s", p.UserID, p.LessonID)] = p
	return p, nil
}
