package common

import (
	"os"
	"strconv"
	"strings"

	"github.com/joho/godotenv"
)

const DefaultFallbackHLSURL = "https://test-streams.mux.dev/x36xhzz/x36xhzz.m3u8"

// Config holds runtime configuration loaded from environment variables (.env).
type Config struct {
	ServerPort         string
	CORSAllowOrigins   string
	UseInMemory        bool
	PostgresDSN        string
	RedisAddr          string
	RedisPassword      string
	RedisDB            int
	JWTSecret          string
	JWTExpireHours     int
	OSSEndpoint        string
	OSSBucket          string
	OSSCDNDomain       string
	OSSAccessKeyID     string
	OSSAccessKeySecret string
	FallbackHLSURL     string
}

// LoadConfig loads environment variables (from .env if present) into Config.
func LoadConfig() Config {
	_ = godotenv.Load()

	redisDB, err := strconv.Atoi(getEnv("REDIS_DB", "0"))
	if err != nil {
		redisDB = 0
	}

	jwtExpireHours, err := strconv.Atoi(getEnv("JWT_EXPIRE_HOURS", "168"))
	if err != nil || jwtExpireHours <= 0 {
		jwtExpireHours = 168
	}

	return Config{
		ServerPort:         getEnv("SERVER_PORT", "8080"),
		CORSAllowOrigins:   getEnv("CORS_ALLOW_ORIGINS", "*"),
		UseInMemory:        strings.EqualFold(os.Getenv("USE_IN_MEMORY"), "true"),
		PostgresDSN:        os.Getenv("POSTGRES_DSN"),
		RedisAddr:          getEnv("REDIS_ADDR", "localhost:6379"),
		RedisPassword:      os.Getenv("REDIS_PASSWORD"),
		RedisDB:            redisDB,
		JWTSecret:          os.Getenv("JWT_SECRET"),
		JWTExpireHours:     jwtExpireHours,
		OSSEndpoint:        os.Getenv("OSS_ENDPOINT"),
		OSSBucket:          os.Getenv("OSS_BUCKET"),
		OSSCDNDomain:       os.Getenv("OSS_CDN_DOMAIN"),
		OSSAccessKeyID:     os.Getenv("OSS_ACCESS_KEY_ID"),
		OSSAccessKeySecret: os.Getenv("OSS_ACCESS_KEY_SECRET"),
		FallbackHLSURL:     getEnv("FALLBACK_HLS_URL", DefaultFallbackHLSURL),
	}
}

func getEnv(key, fallback string) string {
	if val := os.Getenv(key); val != "" {
		return val
	}
	return fallback
}
