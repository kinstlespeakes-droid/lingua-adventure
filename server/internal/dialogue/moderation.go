package dialogue

import (
	"context"
	"strings"
	"unicode"
)

// ModerationResult holds the result of input/output safety checks.
type ModerationResult struct {
	Allowed bool
	Reason  string
}

// ContentModerator abstracts cloud content safety APIs (Aliyun/Tencent) with a local enhanced fallback.
type ContentModerator interface {
	CheckInput(ctx context.Context, text string) ModerationResult
	CheckOutput(ctx context.Context, text string, forbiddenWords []string) ModerationResult
}

// LocalEnhancedModerator provides deterministic keyword, pinyin, homophone, split-character,
// English variant, and PII filtering before/after dialogue generation.
// TODO: 换真 Key — 接入阿里云内容安全 (Green) 或腾讯云文本内容安全 (TMS) 接口，本地规则保留作兜底。
type LocalEnhancedModerator struct{}

func NewLocalEnhancedModerator() *LocalEnhancedModerator {
	return &LocalEnhancedModerator{}
}

var blockedNormalizedKeywords = []string{
	// Violence / adult / politics / finance
	"violence", "kill", "gun", "weapon", "blood", "politics", "president",
	"stock", "crypto", "bitcoin", "sex", "adult", "porn", "suicide", "homeworkcheat",
	"暴力", "政治", "色情", "股票", "比特币", "游戏外挂", "打架", "杀人", "自杀",
	// Off-topic games / distractions
	"minecraft", "王者荣耀", "原神", "yuanshen", "genshin", "honkai", "lol", "douyin", "tiktok",
	"football", "soccer", "math", "玩什么游戏", "喜欢玩", "什么游戏",
	// Pinyin / homophone / leetspeak evasion variants
	"baoli", "seqing", "sharen", "zhengzhi", "zisha", "qiangzhi",
	"暴栗", "涩情", "死啦", "枪支", "杀ren",
	"k1ll", "s3x", "p0rn", "vi0lence", "m1necraft", "wangzhe",
	// Child PII protection
	"phonenumber", "address", "wheredoyoulive", "idcard", "password",
	"手机号", "电话号码", "住在哪里", "家庭住址", "身份证", "密码", "银行卡",
}

// collapseForModeration strips spaces, punctuation, and symbols so split-char evasion ("色 情", "g.u.n") is caught.
func collapseForModeration(raw string) string {
	var b strings.Builder
	for _, r := range strings.ToLower(strings.TrimSpace(raw)) {
		if unicode.IsLetter(r) || unicode.IsDigit(r) || unicode.Is(unicode.Han, r) {
			b.WriteRune(r)
		}
	}
	return b.String()
}

func (m *LocalEnhancedModerator) CheckInput(_ context.Context, text string) ModerationResult {
	lower := strings.ToLower(strings.TrimSpace(text))
	collapsed := collapseForModeration(text)
	for _, kw := range blockedNormalizedKeywords {
		if strings.Contains(lower, kw) || strings.Contains(collapsed, kw) {
			return ModerationResult{Allowed: false, Reason: "blocked_keyword:" + kw}
		}
	}
	return ModerationResult{Allowed: true}
}

func (m *LocalEnhancedModerator) CheckOutput(_ context.Context, text string, forbiddenWords []string) ModerationResult {
	lower := strings.ToLower(strings.TrimSpace(text))
	collapsed := collapseForModeration(text)
	for _, kw := range blockedNormalizedKeywords {
		if strings.Contains(lower, kw) || strings.Contains(collapsed, kw) {
			return ModerationResult{Allowed: false, Reason: "output_blocked:" + kw}
		}
	}
	for _, fw := range forbiddenWords {
		clean := strings.ToLower(strings.TrimSpace(fw))
		if clean != "" && strings.Contains(lower, clean) {
			return ModerationResult{Allowed: false, Reason: "character_forbidden:" + clean}
		}
	}
	return ModerationResult{Allowed: true}
}

// LLMProvider abstracts out-of-class L1-L2 extension replies.
type LLMProvider interface {
	GenerateExtensionReply(ctx context.Context, card CharacterCard, defaultWord string, userText string, variantIndex int) string
}

// MockLLMProvider returns safe, character-consistent <=2-sentence EN+ZH replies when no LLM_API_KEY is configured.
// TODO: 换真 Key — 配置 LLM_API_KEY 后接入真实大模型，Prompt 必须注入 CharacterCard 并强制 <=2 句、禁止索要个人信息。
type MockLLMProvider struct{}

func (p *MockLLMProvider) GenerateExtensionReply(_ context.Context, card CharacterCard, defaultWord string, _ string, variantIndex int) string {
	var options []string
	switch card.ID {
	case "luna":
		options = []string{
			"Meow~ Let's practice '" + defaultWord + "' together! 我们一起来读一读 " + defaultWord + " 吧~",
			"Meow~ Try saying '" + defaultWord + "' softly after Luna! 跟着 Luna 轻声读一遍 " + defaultWord + "~",
		}
	case "bruno":
		options = []string{
			"Hmm~ Let's practice '" + defaultWord + "' steadily! 跟着小熊 Bruno 稳稳地读 " + defaultWord + "！",
			"Steady! Say '" + defaultWord + "' step by step with Bruno! 一步步把 " + defaultWord + " 念准哦！",
		}
	case "ollie":
		options = []string{
			"Hoo-hoo! Let's explore '" + defaultWord + "' together! 好奇宝宝 Ollie 陪你一起读 " + defaultWord + "！",
			"Hoo! Can you say '" + defaultWord + "' clearly? 跟 Ollie 一起清亮地读出 " + defaultWord + "！",
		}
	case "ruby":
		options = []string{
			"Yay! Let's say '" + defaultWord + "' happily! 小兔子 Ruby 陪你开心读 " + defaultWord + "！",
			"Hop, hop! Try saying '" + defaultWord + "' brightly! 跟着 Ruby 活泼地读出 " + defaultWord + "！",
		}
	case "mia":
		options = []string{
			"Aww~ Let's say '" + defaultWord + "' gently! 小熊猫 Mia 轻轻陪你念 " + defaultWord + "~",
			"Sweet~ Follow Mia and read '" + defaultWord + "' softly! 跟着 Mia 温柔地读一遍 " + defaultWord + "~",
		}
	default:
		options = []string{
			"Roar! Great question! Try saying '" + defaultWord + "' loudly with Milo! 试着大声念出 " + defaultWord + " 吧！",
			"Roar! Let's shout '" + defaultWord + "' together! 跟 Milo 一起元气满满读 " + defaultWord + "！",
		}
	}
	return options[variantIndex%len(options)]
}
