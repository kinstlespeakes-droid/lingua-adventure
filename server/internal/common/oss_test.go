package common

import (
	"context"
	"io"
	"net/http"
	"strings"
	"testing"
)

type roundTripFunc func(*http.Request) (*http.Response, error)

func (f roundTripFunc) RoundTrip(r *http.Request) (*http.Response, error) {
	return f(r)
}

func TestOSSClientFallbackWhenUnconfigured(t *testing.T) {
	client := NewOSSClient(OSSConfig{})
	if client.IsConfigured() {
		t.Fatal("expected IsConfigured() to be false when OSS env vars are empty")
	}

	url, err := client.UploadVideo(context.Background(), "lessons/L1_01/index.m3u8", strings.NewReader("#EXTM3U"), "application/vnd.apple.mpegurl")
	if err != nil {
		t.Fatalf("expected fallback upload not to error, got: %v", err)
	}
	if url != DefaultFallbackHLSURL {
		t.Fatalf("expected fallback URL %q, got %q", DefaultFallbackHLSURL, url)
	}
}

func TestOSSClientUploadAndCDNURL(t *testing.T) {
	var capturedAuth string
	var capturedURL string

	client := NewOSSClient(OSSConfig{
		Endpoint:        "oss-cn-hangzhou.aliyuncs.com",
		Bucket:          "lingua-media",
		CDNDomain:       "cdn.lingua.example.com",
		AccessKeyID:     "test-ak",
		AccessKeySecret: "test-sk",
	})
	client.httpClient = &http.Client{
		Transport: roundTripFunc(func(r *http.Request) (*http.Response, error) {
			capturedAuth = r.Header.Get("Authorization")
			capturedURL = r.URL.String()
			return &http.Response{
				StatusCode: http.StatusOK,
				Body:       io.NopCloser(strings.NewReader("")),
				Header:     make(http.Header),
			}, nil
		}),
	}

	got, err := client.UploadVideo(context.Background(), "lessons/L1_01/index.m3u8", strings.NewReader("#EXTM3U"), "application/vnd.apple.mpegurl")
	if err != nil {
		t.Fatalf("UploadVideo() unexpected error: %v", err)
	}
	want := "https://cdn.lingua.example.com/lessons/L1_01/index.m3u8"
	if got != want {
		t.Fatalf("UploadVideo() = %q, want %q", got, want)
	}
	if capturedURL != "https://lingua-media.oss-cn-hangzhou.aliyuncs.com/lessons/L1_01/index.m3u8" {
		t.Fatalf("unexpected upload target URL: %s", capturedURL)
	}
	if !strings.HasPrefix(capturedAuth, "OSS test-ak:") {
		t.Fatalf("expected OSS Authorization header, got: %q", capturedAuth)
	}
}
