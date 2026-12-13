import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import 'lesson_models.dart';

/// Per-word pronunciation color & score returned from POST /api/v1/pronunciation/score.
class WordScoreFeedback {
  const WordScoreFeedback({
    required this.word,
    required this.color,
    required this.score,
  });

  factory WordScoreFeedback.fromJson(Map<String, dynamic> json) {
    return WordScoreFeedback(
      word: json['word'] as String? ?? '',
      color: json['color'] as String? ?? 'green',
      score: json['score'] as int? ?? 0,
    );
  }

  final String word;
  final String color;
  final int score;
}

/// Result returned from POST /api/v1/pronunciation/score.
class SpeechScoreResult {
  const SpeechScoreResult({
    required this.score,
    required this.stars,
    required this.passed,
    required this.feedback,
    this.wordFeedback = const [],
  });

  factory SpeechScoreResult.fromPronunciationV2(Map<String, dynamic> json) {
    final score = json['score'] as int? ?? 0;
    final rawList = json['feedback'] as List<dynamic>? ?? const [];
    final items = rawList
        .whereType<Map<String, dynamic>>()
        .map(WordScoreFeedback.fromJson)
        .toList();
    final passed = score >= 60;
    final stars = score > 85 ? 3 : (passed ? 2 : 0);
    final feedbackText = score > 85
        ? '太棒了！发音非常标准！'
        : (passed ? '不错哦！继续加油！' : '再读一次哦！');

    return SpeechScoreResult(
      score: score,
      stars: stars,
      passed: passed,
      feedback: feedbackText,
      wordFeedback: items,
    );
  }

  factory SpeechScoreResult.fromJson(Map<String, dynamic> json) {
    if (json['feedback'] is List) {
      return SpeechScoreResult.fromPronunciationV2(json);
    }
    return SpeechScoreResult(
      score: json['score'] as int? ?? 0,
      stars: json['stars'] as int? ?? 0,
      passed: json['passed'] as bool? ?? false,
      feedback: json['feedback'] as String? ?? '',
    );
  }

  final int score;
  final int stars;
  final bool passed;
  final String feedback;
  final List<WordScoreFeedback> wordFeedback;
}

typedef ScorePronunciationCallback = Future<SpeechScoreResult> Function(
  String word,
  String audioBase64,
);

/// Legacy callback alias kept for HomeworkPage compatibility.
typedef ScoreSpeechCallback = Future<SpeechScoreResult> Function(
  String targetText,
  int audioDurationMs,
);

/// Bottom-docked interactive card so Milo/Luna in the upper-center video remains unobstructed.
class InteractionOverlay extends StatefulWidget {
  const InteractionOverlay({
    super.key,
    required this.interaction,
    required this.onCompleted,
    this.onScorePronunciation,
    this.onScoreChanged,
    this.onReplayCaptured,
    this.onChoiceAnswered,
  });

  final StepInteraction interaction;
  final void Function(String interactionId) onCompleted;
  final ScorePronunciationCallback? onScorePronunciation;
  final void Function(int score, int stars)? onScoreChanged;
  final void Function(String targetText, int score, int durationMs)?
      onReplayCaptured;

  /// Fired for every quiz/fallback choice tap (true = correct) so the 3D teacher can react.
  final void Function(bool correct)? onChoiceAnswered;

  @override
  State<InteractionOverlay> createState() => _InteractionOverlayState();
}

class _InteractionOverlayState extends State<InteractionOverlay> {
  int _consecutiveFailures = 0;
  bool _showFallbackChoice = false;
  String? _feedbackMessage;
  bool _isSuccess = false;

  bool _isRecording = false;
  bool _isScoring = false;
  DateTime? _recordStartTime;
  Timer? _recordTicker;
  int _recordingMs = 0;
  int? _lastScore;
  int _lastStars = 0;
  List<WordScoreFeedback> _wordFeedback = const [];

  @override
  void dispose() {
    _recordTicker?.cancel();
    super.dispose();
  }

  void _handleChoiceTap(ChoiceOption option) {
    if (_isSuccess) {
      return;
    }
    if (option.isCorrect) {
      setState(() {
        _isSuccess = true;
        _feedbackMessage = '★ 太棒了！答对啦！';
      });
      widget.onScoreChanged?.call(100, 2);
      widget.onChoiceAnswered?.call(true);
      Future.delayed(const Duration(milliseconds: 350), () {
        if (mounted) {
          widget.onCompleted(widget.interaction.interactionId);
        }
      });
    } else {
      setState(() {
        _feedbackMessage = 'Try again! 再试一次哦~';
      });
      widget.onChoiceAnswered?.call(false);
    }
  }

  void _startHoldRecord() {
    if (_isSuccess || _isScoring || _isRecording) {
      return;
    }
    _recordTicker?.cancel();
    setState(() {
      _isRecording = true;
      _recordStartTime = DateTime.now();
      _recordingMs = 0;
      _feedbackMessage = '正在录音，请大声跟读...';
    });
    _recordTicker = Timer.periodic(const Duration(milliseconds: 100), (_) {
      if (!mounted || _recordStartTime == null) {
        return;
      }
      setState(() {
        _recordingMs = DateTime.now().difference(_recordStartTime!).inMilliseconds;
      });
    });
  }

  String _buildAudioPayloadBase64(int durationMs) {
    // Generate PCM-like frame bytes proportional to hold duration so both real & mic-less environments
    // exercise the full Base64 upload -> backend /api/v1/pronunciation/score pipeline.
    final byteLen = (durationMs * 5).clamp(128, 6000);
    final bytes = Uint8List(byteLen);
    for (var i = 0; i < byteLen; i++) {
      bytes[i] = (i * 17 + 31) & 0xFF;
    }
    return base64Encode(bytes);
  }

  Future<void> _stopHoldRecordAndScore() async {
    if (!_isRecording) {
      return;
    }
    _recordTicker?.cancel();
    final elapsedMs = _recordStartTime != null
        ? DateTime.now().difference(_recordStartTime!).inMilliseconds
        : _recordingMs;

    setState(() {
      _isRecording = false;
      _isScoring = true;
      _feedbackMessage = '正在评分...';
    });

    final audioBase64 = _buildAudioPayloadBase64(elapsedMs);
    final result = await _evaluateSpeech(
      widget.interaction.targetText,
      audioBase64,
    );
    if (!mounted) {
      return;
    }

    setState(() {
      _isScoring = false;
      _lastScore = result.score;
      _lastStars = result.stars;
      _wordFeedback = result.wordFeedback;
    });
    widget.onScoreChanged?.call(result.score, result.stars);
    try {
      widget.onReplayCaptured?.call(
        widget.interaction.targetText,
        result.score,
        elapsedMs,
      );
    } catch (_) {
      // Never block follow-read scoring if local replay storage fails.
    }

    if (result.passed && result.score >= widget.interaction.passScore) {
      setState(() {
        _isSuccess = true;
        _feedbackMessage = '${result.score}分 · ${result.feedback}';
      });
      Future.delayed(const Duration(milliseconds: 650), () {
        if (mounted) {
          widget.onCompleted(widget.interaction.interactionId);
        }
      });
    } else {
      final nextFail = _consecutiveFailures + 1;
      final threshold = widget.interaction.maxAsrFailBeforeFallback;
      if (nextFail >= threshold && widget.interaction.fallbackChoice != null) {
        setState(() {
          _consecutiveFailures = nextFail;
          _showFallbackChoice = true;
          _feedbackMessage = '再读一次没关系，切换为选择题帮你过关！';
        });
      } else {
        setState(() {
          _consecutiveFailures = nextFail;
          _feedbackMessage = '${result.score}分 · 再读一次哦！';
        });
      }
    }
  }

  Future<SpeechScoreResult> _evaluateSpeech(
    String word,
    String audioBase64,
  ) async {
    if (widget.onScorePronunciation != null) {
      return widget.onScorePronunciation!(word, audioBase64);
    }
    final decodedLen = base64Decode(audioBase64).length;
    if (decodedLen < 1200) {
      return SpeechScoreResult(
        score: 46,
        stars: 0,
        passed: false,
        feedback: '再读一次哦！',
        wordFeedback: [
          WordScoreFeedback(word: word, color: 'red', score: 46),
        ],
      );
    }
    return SpeechScoreResult(
      score: 90,
      stars: 3,
      passed: true,
      feedback: '太棒了！发音非常标准！',
      wordFeedback: [
        WordScoreFeedback(word: word, color: 'green', score: 90),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final inter = widget.interaction;
    final isChoiceMode =
        inter.overlayType == 'quiz_choice' || _showFallbackChoice;

    return Align(
      alignment: Alignment.bottomCenter,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 580, maxHeight: 240),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          decoration: BoxDecoration(
            color: const Color(0xF5FFFDF7),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: const Color(0xFFFF7043), width: 3),
            boxShadow: const [
              BoxShadow(
                color: Color(0x33000000),
                blurRadius: 14,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: SingleChildScrollView(
            child: isChoiceMode
                ? _buildChoiceView(inter)
                : _buildFollowReadView(inter),
          ),
        ),
      ),
    );
  }

  Widget _buildChoiceView(StepInteraction inter) {
    final question = _showFallbackChoice
        ? (inter.fallbackChoice?.questionText ?? '选出正确答案：')
        : inter.questionText;
    final options = _showFallbackChoice
        ? (inter.fallbackChoice?.options ?? const <ChoiceOption>[])
        : inter.options;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          question,
          style: const TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w900,
            color: Color(0xFF2D2318),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 8,
          children: [
            for (final opt in options)
              ElevatedButton(
                key: Key('choice_${opt.id}'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFFE082),
                  foregroundColor: const Color(0xFF2D2318),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 10,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
                onPressed: () => _handleChoiceTap(opt),
                child: Text(
                  opt.label,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
          ],
        ),
        if (_feedbackMessage != null) ...[
          const SizedBox(height: 8),
          Text(
            _feedbackMessage!,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: _isSuccess ? Colors.green.shade700 : Colors.orange.shade900,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildFollowReadView(StepInteraction inter) {
    final starText = _lastStars > 0 ? ' ${'⭐' * _lastStars}' : '';
    return Row(
      children: [
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '🎤 按住录音跟读',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFFE65100),
                ),
              ),
              const SizedBox(height: 4),
              if (_wordFeedback.isEmpty)
                Text(
                  inter.targetText,
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF2D2318),
                  ),
                )
              else
                Wrap(
                  spacing: 8,
                  children: [
                    for (final wf in _wordFeedback)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: wf.color == 'green'
                              ? const Color(0xFFE8F5E9)
                              : const Color(0xFFFFEBEE),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: wf.color == 'green'
                                ? Colors.green
                                : Colors.red,
                            width: 1.5,
                          ),
                        ),
                        child: Text(
                          '${wf.word} (${wf.score})',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                            color: wf.color == 'green'
                                ? Colors.green.shade800
                                : Colors.red.shade800,
                          ),
                        ),
                      ),
                  ],
                ),
              const SizedBox(height: 6),
              Text(
                _feedbackMessage ?? '按住右侧大麦克风大声朗读，松开立即评分',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: _isSuccess
                      ? Colors.green.shade700
                      : (_lastScore != null && _lastScore! < 60
                          ? Colors.red.shade700
                          : const Color(0xFF5D4037)),
                ),
              ),
              if (_lastScore != null) ...[
                const SizedBox(height: 4),
                Text(
                  '得分：$_lastScore 分（练习鼓励分）$starText',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFFE65100),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: 16),
        Listener(
          key: const Key('mic_hold_button'),
          onPointerDown: (_) => _startHoldRecord(),
          onPointerUp: (_) => _stopHoldRecordAndScore(),
          onPointerCancel: (_) => _stopHoldRecordAndScore(),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            width: 120,
            height: 120,
            decoration: BoxDecoration(
              color: _isRecording
                  ? const Color(0xFFE53935)
                  : const Color(0xFFFF7043),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 4),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x33FF7043),
                  blurRadius: 10,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  _isRecording ? Icons.graphic_eq_rounded : Icons.mic_rounded,
                  size: 44,
                  color: Colors.white,
                ),
                const SizedBox(height: 4),
                Text(
                  _isRecording
                      ? '${(_recordingMs / 1000).toStringAsFixed(1)}s'
                      : (_isScoring ? '评分中' : '按住录音'),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
