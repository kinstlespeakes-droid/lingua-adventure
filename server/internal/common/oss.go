package common

import (
	"context"
	"crypto/hmac"
	"crypto/sha1"
	"encoding/base64"
	"fmt"
	"io"
	"net/http"
	"strings"
	"time"
)

// OSSConfig stores Aliyun OSS and CDN settings loaded from environment variables.
type OSSConfig struct {
	Endpoint        string
	Bucket          string
	CDNDomain       string
	AccessKeyID     string
	AccessKeySecret string
	FallbackHLSURL  string
}

// OSSClient uploads video assets to Aliyun OSS and constructs CDN playback URLs.
// When OSS credentials are not configured, it transparently falls back to FallbackHLSURL.
type OSSClient struct {
	cfg        OSSConfig
	httpClient *http.Client
}

// NewOSSClient creates an OSSClient using environment-backed configuration.
func NewOSSClient(cfg OSSConfig) *OSSClient {
	if strings.TrimSpace(cfg.FallbackHLSURL) == "" {
		cfg.FallbackHLSURL = DefaultFallbackHLSURL
	}
	return &OSSClient{
		cfg: cfg,
		httpClient: &http.Client{
			Timeout: 30 * time.Second,
		},
	}
}

// IsConfigured reports whether all required Aliyun OSS and CDN variables are present.
func (c *OSSClient) IsConfigured() bool {
	return strings.TrimSpace(c.cfg.Endpoint) != "" &&
		strings.TrimSpace(c.cfg.Bucket) != "" &&
		strings.TrimSpace(c.cfg.CDNDomain) != "" &&
		strings.TrimSpace(c.cfg.AccessKeyID) != "" &&
		strings.TrimSpace(c.cfg.AccessKeySecret) != ""
}

// BuildCDNURL returns the CDN URL for an object key, or the fallback HLS URL when OSS is unconfigured.
func (c *OSSClient) BuildCDNURL(objectKey string) string {
	if !c.IsConfigured() {
		return c.cfg.FallbackHLSURL
	}
	domain := strings.TrimRight(c.cfg.CDNDomain, "/")
	if !strings.HasPrefix(domain, "http://") && !strings.HasPrefix(domain, "https://") {
		domain = "https://" + domain
	}
	key := strings.TrimLeft(objectKey, "/")
	return fmt.Sprintf("%s/%s", domain, key)
}

// ResolveVideoURL returns existingURL if already present, or builds/falls back to a playable HLS URL.
func (c *OSSClient) ResolveVideoURL(existingURL, objectKey string) string {
	if !c.IsConfigured() {
		if strings.TrimSpace(existingURL) != "" {
			return existingURL
		}
		return c.cfg.FallbackHLSURL
	}
	if strings.TrimSpace(objectKey) != "" {
		return c.BuildCDNURL(objectKey)
	}
	if strings.TrimSpace(existingURL) != "" {
		return existingURL
	}
	return c.cfg.FallbackHLSURL
}

// UploadVideo uploads a video stream to Aliyun OSS using HMAC-SHA1 Authorization and returns its CDN URL.
// If OSS credentials are missing, it safely degrades and returns FallbackHLSURL without failing.
func (c *OSSClient) UploadVideo(ctx context.Context, objectKey string, body io.Reader, contentType string) (string, error) {
	if !c.IsConfigured() {
		return c.cfg.FallbackHLSURL, nil
	}
	key := strings.TrimLeft(objectKey, "/")
	if key == "" {
		return "", fmt.Errorf("object_key must not be empty")
	}
	if contentType == "" {
		contentType = "application/vnd.apple.mpegurl"
	}

	endpoint := strings.TrimPrefix(strings.TrimPrefix(strings.TrimSpace(c.cfg.Endpoint), "https://"), "http://")
	endpoint = strings.TrimRight(endpoint, "/")
	uploadURL := fmt.Sprintf("https://%s.%s/%s", c.cfg.Bucket, endpoint, key)

	req, err := http.NewRequestWithContext(ctx, http.MethodPut, uploadURL, body)
	if err != nil {
		return "", fmt.Errorf("create oss put request: %w", err)
	}

	dateHeader := time.Now().UTC().Format(http.TimeFormat)
	canonicalResource := fmt.Sprintf("/%s/%s", c.cfg.Bucket, key)
	stringToSign := fmt.Sprintf("PUT\n\n%s\n%s\n%s", contentType, dateHeader, canonicalResource)
	signature := signOSS(c.cfg.AccessKeySecret, stringToSign)

	req.Header.Set("Date", dateHeader)
	req.Header.Set("Content-Type", contentType)
	req.Header.Set("Authorization", fmt.Sprintf("OSS %s:%s", c.cfg.AccessKeyID, signature))

	resp, err := c.httpClient.Do(req)
	if err != nil {
		return "", fmt.Errorf("upload to oss: %w", err)
	}
	defer resp.Body.Close()

	if resp.StatusCode < 200 || resp.StatusCode >= 300 {
		respBody, _ := io.ReadAll(io.LimitReader(resp.Body, 1024))
		return "", fmt.Errorf("oss upload failed with status %d: %s", resp.StatusCode, string(respBody))
	}

	return c.BuildCDNURL(key), nil
}

func signOSS(secret, stringToSign string) string {
	mac := hmac.New(sha1.New, []byte(secret))
	_, _ = mac.Write([]byte(stringToSign))
	return base64.StdEncoding.EncodeToString(mac.Sum(nil))
}
