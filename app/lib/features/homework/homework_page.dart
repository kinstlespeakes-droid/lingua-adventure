import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/storage/homework_storage_service.dart';
import '../character/character_provider.dart';
import '../lesson/interaction_overlay.dart';
import '../lesson/l1_curriculum_data.dart';
import '../lesson/word_speaker.dart';

/// Kid-friendly 3-question homework page supporting any L1_01 - L1_12 lesson.
class HomeworkPage extends ConsumerStatefulWidget {
  const HomeworkPage({
    super.key,
    this.lessonId = 'L1_02',
    this.onScoreSpeech,
  });

  final String lessonId;
  final ScoreSpeechCallback? onScoreSpeech;

  @override
  ConsumerState<HomeworkPage> createState() => _HomeworkPageState();
}

class _HomeworkPageState extends ConsumerState<HomeworkPage> {
  static const Color _bgCream = Color(0xFFFFF8E7);
  static const Color _topBarColor = Color(0xFFFFE082);
  static const Color _orangeMain = Color(0xFFFF7043);
  static const Color _blueMain = Color(0xFF29B6F6);
  static const Color _greenMain = Color(0xFF66BB6A);
  static const Color _amberStar = Color(0xFFFFCA28);
  static const Color _inkDark = Color(0xFF2D2318);

  late String _activeLessonId;
  int _questionIndex = 0; // 0, 1, 2; 3 = summary
  bool _showWrongBook = false;
  int _correctCount = 0;
  final List<WrongQuestionItem> _wrongItems = [];
  String? _feedback;
  bool _questionAnswered = false;

  bool _isRecording = false;
  bool _isScoring = false;
  DateTime? _recordStart;
  Timer? _recordTicker;
  int _recordingMs = 0;
  int? _q2Score;

  L1LessonCurriculum get _curriculum => L1Curriculum.forLesson(_activeLessonId);

  @override
  void initState() {
    super.initState();
    _activeLessonId = widget.lessonId;
    WordSpeaker.speak(
      _curriculum.words.first.word,
      characterId: ref.read(characterProvider).idString,
    );
  }

  @override
  void dispose() {
    _recordTicker?.cancel();
    super.dispose();
  }

  Future<void> _submitChoiceQuestion({
    required String questionTitle,
    required String selectedLabel,
    required String correctLabel,
    required bool isCorrect,
  }) async {
    if (_questionAnswered) {
      return;
    }
    setState(() {
      _questionAnswered = true;
      if (isCorrect) {
        _correctCount++;
        _feedback = '★ 太棒了！答对啦！';
      } else {
        _wrongItems.add(
          WrongQuestionItem(
            questionTitle: questionTitle,
            yourAnswer: selectedLabel,
            correctAnswer: correctLabel,
            category: _questionIndex == 0 ? '听辨错' : '认读错',
          ),
        );
        _feedback = '加油！正确答案是：$correctLabel（已加入错题本）';
      }
    });

    await Future<void>.delayed(const Duration(milliseconds: 650));
    if (!mounted) {
      return;
    }
    _advanceNext();
  }

  void _startHoldRecord() {
    if (_questionAnswered || _isScoring || _isRecording) {
      return;
    }
    _recordTicker?.cancel();
    setState(() {
      _isRecording = true;
      _recordStart = DateTime.now();
      _recordingMs = 0;
      _feedback = '正在录音，请大声跟读...';
    });
    _recordTicker = Timer.periodic(const Duration(milliseconds: 100), (_) {
      if (!mounted || _recordStart == null) {
        return;
      }
      setState(() {
        _recordingMs = DateTime.now().difference(_recordStart!).inMilliseconds;
      });
    });
  }

  Future<void> _stopHoldRecordAndScore() async {
    if (!_isRecording) {
      return;
    }
    _recordTicker?.cancel();
    final elapsedMs = _recordStart != null
        ? DateTime.now().difference(_recordStart!).inMilliseconds
        : _recordingMs;

    setState(() {
      _isRecording = false;
      _isScoring = true;
      _feedback = '正在评分...';
    });

    final targetWord = _curriculum.words[1].word;
    final result = await _evaluateFollowRead(targetWord, elapsedMs);
    if (!mounted) {
      return;
    }

    final passed = result.passed && result.score >= 60;
    setState(() {
      _isScoring = false;
      _q2Score = result.score;
      _questionAnswered = true;
      if (passed) {
        _correctCount++;
        _feedback = '${result.score}分（练习鼓励分 · Mock 演示分）· ${result.feedback}';
      } else {
        _wrongItems.add(
          WrongQuestionItem(
            questionTitle: '跟读单词：${_curriculum.words[1].zh}',
            yourAnswer: '发音得分 ${result.score} 分（练习鼓励分）',
            correctAnswer: '$targetWord (>=60 分通过)',
            category: '发音错',
          ),
        );
        _feedback = '${result.score}分（练习鼓励分，低于 60 分），已记入错题本！';
      }
    });

    await Future<void>.delayed(const Duration(milliseconds: 800));
    if (!mounted) {
      return;
    }
    _advanceNext();
  }

  Future<SpeechScoreResult> _evaluateFollowRead(
    String targetText,
    int durationMs,
  ) async {
    if (widget.onScoreSpeech != null) {
      return widget.onScoreSpeech!(targetText, durationMs);
    }
    try {
      final raw = await ref.read(apiClientProvider).scorePronunciation(
            targetText: targetText,
            audioDurationMs: durationMs,
          );
      return SpeechScoreResult.fromJson(raw);
    } catch (_) {
      if (durationMs < 450) {
        return const SpeechScoreResult(
          score: 45,
          stars: 0,
          passed: false,
          feedback: '声音太短啦，再读一次！',
        );
      }
      return const SpeechScoreResult(
        score: 89,
        stars: 3,
        passed: true,
        feedback: '太棒了！发音很清晰！',
      );
    }
  }

  void _advanceNext() {
    if (_questionIndex < 2) {
      setState(() {
        _questionIndex++;
        _feedback = null;
        _questionAnswered = false;
      });
    } else {
      final finalScore = ((_correctCount / 3) * 100).round();
      ref.read(homeworkStateProvider.notifier).completeHomework(
            score: finalScore,
            wrongItems: List<WrongQuestionItem>.from(_wrongItems),
            lessonId: _activeLessonId,
          );
      setState(() {
        _questionIndex = 3;
        _feedback = null;
        _questionAnswered = false;
      });
    }
  }

  void _restartHomework({String? nextLessonId}) {
    setState(() {
      if (nextLessonId != null) {
        _activeLessonId = nextLessonId;
      }
      _questionIndex = 0;
      _showWrongBook = false;
      _correctCount = 0;
      _wrongItems.clear();
      _feedback = null;
      _questionAnswered = false;
      _q2Score = null;
    });
    WordSpeaker.speak(
      _curriculum.words.first.word,
      characterId: ref.read(characterProvider).idString,
    );
  }

  @override
  Widget build(BuildContext context) {
    final savedState = ref.watch(homeworkStateProvider);
    final displayedWrongItems =
        _questionIndex < 3 ? _wrongItems : savedState.wrongItems;

    return Scaffold(
      backgroundColor: _bgCream,
      appBar: AppBar(
        backgroundColor: _topBarColor,
        foregroundColor: _inkDark,
        elevation: 0,
        leading: IconButton(
          key: const Key('homework_back_button'),
          icon: const Icon(Icons.arrow_back_rounded, size: 28),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/home');
            }
          },
        ),
        title: Text(
          '今日冒险作业 · ${_curriculum.zhTitle}',
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w900,
            color: _inkDark,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                key: const Key('homework_lesson_selector'),
                value: _activeLessonId,
                items: [
                  for (final entry in L1Curriculum.byLessonId.entries)
                    DropdownMenuItem(
                      value: entry.key,
                      child: Text(
                        entry.value.zhTitle,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                ],
                onChanged: (val) {
                  if (val != null) {
                    _restartHomework(nextLessonId: val);
                  }
                },
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: OutlinedButton.icon(
              key: const Key('wrong_book_toggle'),
              style: OutlinedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: _inkDark,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
              onPressed: () => setState(() => _showWrongBook = !_showWrongBook),
              icon: const Icon(Icons.menu_book_rounded, size: 22),
              label: Text(
                '错题本 (${displayedWrongItems.length})',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: _showWrongBook
              ? _buildWrongBookView(displayedWrongItems)
              : _buildQuizBody(),
        ),
      ),
    );
  }

  Widget _buildQuizBody() {
    if (_questionIndex == 3) {
      return _buildSummaryCard();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(
              '第 ${_questionIndex + 1} / 3 题',
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w900,
                color: _inkDark,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: LinearProgressIndicator(
                  value: (_questionIndex + 1) / 3,
                  minHeight: 14,
                  backgroundColor: const Color(0xFFFFECB3),
                  valueColor: const AlwaysStoppedAnimation<Color>(_orangeMain),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Expanded(
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: const Color(0xFFFFCC80), width: 3),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x14000000),
                  blurRadius: 12,
                  offset: Offset(0, 5),
                ),
              ],
            ),
            child: SingleChildScrollView(
              child: switch (_questionIndex) {
                0 => _buildQuestion1ListenPick(),
                1 => _buildQuestion2FollowRead(),
                _ => _buildQuestion3Spelling(),
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildQuestion1ListenPick() {
    final targetWord = _curriculum.words.first;
    final charId = ref.watch(characterProvider).idString;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                '1. 听音选图：听发音，选出正确的图片！',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                  color: _inkDark,
                ),
              ),
            ),
            ElevatedButton.icon(
              key: const Key('q1_play_audio'),
              style: ElevatedButton.styleFrom(
                backgroundColor: _blueMain,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
              onPressed: () =>
                  WordSpeaker.speak(targetWord.word, characterId: charId),
              icon: const Icon(Icons.volume_up_rounded, size: 26),
              label: const Text(
                '听发音',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 2,
          mainAxisSpacing: 14,
          crossAxisSpacing: 14,
          childAspectRatio: 2.8,
          children: [
            for (final opt in _curriculum.words)
              InkWell(
                key: Key('q1_opt_${opt.word}'),
                borderRadius: BorderRadius.circular(22),
                onTap: () => _submitChoiceQuestion(
                  questionTitle: '听音选图：${targetWord.zh}',
                  selectedLabel: opt.zh,
                  correctLabel: '${targetWord.emoji} ${targetWord.zh}',
                  isCorrect: opt.word == targetWord.word,
                ),
                child: Container(
                  decoration: BoxDecoration(
                    color: opt.color,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: _orangeMain, width: 2),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(opt.emoji, style: const TextStyle(fontSize: 38)),
                      const SizedBox(width: 14),
                      Text(
                        opt.zh,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                          color: _inkDark,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        if (_feedback != null) ...[
          const SizedBox(height: 16),
          Text(
            _feedback!,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w900,
              color: Color(0xFFE65100),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildQuestion2FollowRead() {
    final target = _curriculum.words[1];
    final charId = ref.watch(characterProvider).idString;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        const Align(
          alignment: Alignment.centerLeft,
          child: Text(
            '2. 跟读评分：按住大麦克风大声读出单词（60 分以上过关，当前为 Mock 演示评分）！',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w900,
              color: _inkDark,
            ),
          ),
        ),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
          decoration: BoxDecoration(
            color: const Color(0xFFFFF8E1),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: _amberStar, width: 2.5),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                target.word,
                style: const TextStyle(
                  fontSize: 34,
                  fontWeight: FontWeight.w900,
                  color: _inkDark,
                ),
              ),
              const SizedBox(width: 16),
              IconButton(
                icon: const Icon(Icons.volume_up_rounded, size: 32, color: _blueMain),
                onPressed: () =>
                    WordSpeaker.speak(target.word, characterId: charId),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Listener(
          key: const Key('hw_mic_hold_button'),
          onPointerDown: (_) => _startHoldRecord(),
          onPointerUp: (_) => _stopHoldRecordAndScore(),
          onPointerCancel: (_) => _stopHoldRecordAndScore(),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            width: 136,
            height: 136,
            decoration: BoxDecoration(
              color: _isRecording ? const Color(0xFFE53935) : _orangeMain,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 5),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x33FF7043),
                  blurRadius: 12,
                  offset: Offset(0, 5),
                ),
              ],
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  _isRecording ? Icons.graphic_eq_rounded : Icons.mic_rounded,
                  size: 48,
                  color: Colors.white,
                ),
                const SizedBox(height: 4),
                Text(
                  _isRecording
                      ? '${(_recordingMs / 1000).toStringAsFixed(1)}s'
                      : (_isScoring ? '评分中' : '按住录音'),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (_q2Score != null || _feedback != null) ...[
          const SizedBox(height: 14),
          Text(
            _feedback ?? '',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w900,
              color: Color(0xFFE65100),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildQuestion3Spelling() {
    final targetWord = _curriculum.words.first;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: Text(
            '3. 拼写填空：选出正确字母，补全「${targetWord.zh}」的英文单词！',
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w900,
              color: _inkDark,
            ),
          ),
        ),
        const SizedBox(height: 22),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 18),
          decoration: BoxDecoration(
            color: const Color(0xFFE1F5FE),
            borderRadius: BorderRadius.circular(24),
          ),
          child: Text(
            '${targetWord.emoji}   ${_curriculum.spellingTemplate}',
            style: const TextStyle(
              fontSize: 38,
              fontWeight: FontWeight.w900,
              letterSpacing: 4,
              color: _inkDark,
            ),
          ),
        ),
        const SizedBox(height: 24),
        Wrap(
          spacing: 18,
          runSpacing: 14,
          children: [
            for (final letter in _curriculum.spellingChoices)
              ElevatedButton(
                key: Key('q3_letter_$letter'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _amberStar,
                  foregroundColor: _inkDark,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 34,
                    vertical: 18,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(22),
                  ),
                ),
                onPressed: () => _submitChoiceQuestion(
                  questionTitle: '拼写填空：${_curriculum.spellingTemplate}',
                  selectedLabel: letter,
                  correctLabel: _curriculum.spellingMissingLetter,
                  isCorrect: letter == _curriculum.spellingMissingLetter,
                ),
                child: Text(
                  letter,
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
          ],
        ),
        if (_feedback != null) ...[
          const SizedBox(height: 16),
          Text(
            _feedback!,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w900,
              color: Color(0xFFE65100),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildSummaryCard() {
    final finalScore = ((_correctCount / 3) * 100).round();
    final totalStars = ref.watch(homeworkStateProvider).totalStars;

    return Center(
      child: Container(
        key: const Key('homework_summary_card'),
        constraints: const BoxConstraints(maxWidth: 640),
        padding: const EdgeInsets.all(28),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: _greenMain, width: 3),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('🎉', style: TextStyle(fontSize: 52)),
              const SizedBox(height: 8),
              const Text(
                '今日 3 个任务已完成！',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                  color: _inkDark,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                '综合得分：$finalScore 分   ·   奖励 ⭐ 5 颗（总计 ⭐ $totalStars 颗）',
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFFE65100),
                ),
              ),
              const SizedBox(height: 16),
              if (_wrongItems.isEmpty)
                const Text(
                  '全对通关，太厉害啦！错题本暂无错题。',
                  style: TextStyle(fontSize: 18, color: Color(0xFF2E7D32)),
                )
              else
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF3E0),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '已收入错题本（${_wrongItems.length} 题）：',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          color: _inkDark,
                        ),
                      ),
                      const SizedBox(height: 6),
                      for (final w in _wrongItems)
                        Text(
                          '• ${w.questionTitle}（你的答案：${w.yourAnswer}，正确：${w.correctAnswer}）',
                          style: const TextStyle(fontSize: 18, color: _inkDark),
                        ),
                    ],
                  ),
                ),
              const SizedBox(height: 22),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 14,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(22),
                      ),
                    ),
                    onPressed: () => _restartHomework(),
                    child: const Text(
                      '再做一遍',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  ElevatedButton(
                    key: const Key('homework_done_home_btn'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _orangeMain,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 28,
                        vertical: 14,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(22),
                      ),
                    ),
                    onPressed: () => context.go('/home'),
                    child: const Text(
                      '返回首页',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildWrongBookView(List<WrongQuestionItem> items) {
    return Container(
      key: const Key('wrong_book_view'),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: _orangeMain, width: 3),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  '📒 我的错题本',
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w900,
                    color: _inkDark,
                  ),
                ),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _orangeMain,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
                onPressed: () => setState(() => _showWrongBook = false),
                child: const Text('返回做题', style: TextStyle(fontSize: 18)),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Expanded(
            child: items.isEmpty
                ? const Center(
                    child: Text(
                      '太棒了！错题本里还没有错题哦！',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF2E7D32),
                      ),
                    ),
                  )
                : ListView.separated(
                    itemCount: items.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (context, idx) {
                      final item = items[idx];
                      return Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF3E0),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.questionTitle,
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w900,
                                color: _inkDark,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '你的回答：${item.yourAnswer}   |   正确答案：${item.correctAnswer}',
                              style: const TextStyle(
                                fontSize: 18,
                                color: Color(0xFF5D4037),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
