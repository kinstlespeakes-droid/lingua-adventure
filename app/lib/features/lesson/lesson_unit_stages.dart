import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config/app_settings_service.dart';
import '../../core/storage/homework_storage_service.dart';
import '../../core/storage/star_ledger_service.dart';
import '../album/word_album_service.dart';
import '../character/character_3d_view.dart';
import '../character/character_provider.dart';
import 'l1_curriculum_data.dart';
import 'lesson_unit_content.dart';
import 'word_speaker.dart';

const Color _inkDark = Color(0xFF2D2318);
const Color _orangeMain = Color(0xFFFF7043);
const Color _blueMain = Color(0xFF29B6F6);
const Color _amberStar = Color(0xFFFFCA28);

/// Adaptive title header with >=24dp horizontal margin, wrapping/shrinking cleanly without clipping.
class AdaptiveLessonTitleBanner extends StatelessWidget {
  const AdaptiveLessonTitleBanner({
    super.key,
    required this.title,
    required this.subtitle,
  });

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFFFFE082), Color(0xFFFFF3E0)],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        borderRadius: BorderRadius.vertical(top: Radius.circular(21)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              title,
              maxLines: 2,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w900,
                color: _inkDark,
              ),
            ),
          ),
          if (subtitle.isNotEmpty)
            Text(
              subtitle,
              maxLines: 2,
              overflow: TextOverflow.visible,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: Color(0xFF5D4037),
              ),
            ),
        ],
      ),
    );
  }
}

/// Unit 1: Warm Up Song with animated sky/notes, karaoke lyrics, and sing-along button.
class WarmUpUnitView extends ConsumerStatefulWidget {
  const WarmUpUnitView({
    super.key,
    required this.bundle,
    required this.isCompleted,
    required this.onCompleteUnit,
  });

  final LessonUnitBundle bundle;
  final bool isCompleted;
  final VoidCallback onCompleteUnit;

  @override
  ConsumerState<WarmUpUnitView> createState() => _WarmUpUnitViewState();
}

class _WarmUpUnitViewState extends ConsumerState<WarmUpUnitView> {
  int _activeLine = 0;
  bool _singing = false;
  Timer? _karaokeTimer;

  @override
  void dispose() {
    _karaokeTimer?.cancel();
    super.dispose();
  }

  void _startSingAlong() {
    _karaokeTimer?.cancel();
    setState(() {
      _singing = true;
      _activeLine = 0;
    });
    final charId = ref.read(characterProvider).idString;
    WordSpeaker.speak('morning', characterId: charId);
    ref.read(characterProvider.notifier).setMood(CharacterMood.happy);

    _karaokeTimer = Timer.periodic(const Duration(seconds: 2), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_activeLine + 1 < widget.bundle.lyrics.length) {
        setState(() => _activeLine++);
      } else {
        t.cancel();
        setState(() => _singing = false);
        widget.onCompleteUnit();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final charState = ref.watch(characterProvider);
    final line = widget.bundle.lyrics[_activeLine];

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Left Stage
        Expanded(
          flex: 7,
          child: Container(
            key: const Key('unit_stage_warmup'),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFB3E5FC), Color(0xFFFFF9C4), Color(0xFFC8E6C9)],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: _amberStar, width: 3),
            ),
            child: Column(
              children: [
                AdaptiveLessonTitleBanner(
                  title: widget.bundle.displayTitle,
                  subtitle: '${widget.bundle.songTitle} · 1-2 分钟律动热身',
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(line.cueEmoji, style: const TextStyle(fontSize: 44)),
                            const SizedBox(width: 16),
                            Character3DView(
                              character: charState.selected,
                              mood: _singing ? CharacterMood.happy : charState.mood,
                              size: 130,
                            ),
                            const SizedBox(width: 16),
                            const Text('🎶', style: TextStyle(fontSize: 40)),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.94),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: _orangeMain, width: 2.5),
                          ),
                          child: Column(
                            children: [
                              Text(
                                line.en,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 23,
                                  fontWeight: FontWeight.w900,
                                  color: Color(0xFFE65100),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                line.zh,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF5D4037),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        ElevatedButton.icon(
                          key: const Key('warmup_sing_btn'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _orangeMain,
                            foregroundColor: Colors.white,
                            minimumSize: const Size(220, 56),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
                          ),
                          onPressed: _startSingAlong,
                          icon: Icon(_singing ? Icons.graphic_eq : Icons.music_note, size: 26),
                          label: Text(
                            _singing ? '正在跟唱中...' : '🎤 一起唱（不强制评分）',
                            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 16),
        // Right Panel
        Expanded(
          flex: 4,
          child: _RightUnitPanel(
            title: '🎵 本单元：热身儿歌',
            goal: '听唱本课主题儿歌，进入英语状态',
            isCompleted: widget.isCompleted,
            onComplete: widget.onCompleteUnit,
            child: ListView.separated(
              itemCount: widget.bundle.lyrics.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (_, i) {
                final item = widget.bundle.lyrics[i];
                final active = i == _activeLine;
                return InkWell(
                  onTap: () {
                    setState(() => _activeLine = i);
                    WordSpeaker.speak('sun', characterId: charState.idString);
                  },
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: active ? const Color(0xFFFFF8E1) : const Color(0xFFF5F5F5),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: active ? _orangeMain : Colors.transparent,
                        width: 2,
                      ),
                    ),
                    child: Text(
                      '${item.cueEmoji} ${item.en}\n${item.zh}',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: active ? FontWeight.w900 : FontWeight.w600,
                        color: _inkDark,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

/// Unit 2: Story with 4 scenes, 8 lines, word highlight, pause/prev, and comprehension quiz.
class StoryUnitView extends ConsumerStatefulWidget {
  const StoryUnitView({
    super.key,
    required this.bundle,
    required this.isCompleted,
    required this.onCompleteUnit,
    required this.onWrongQuiz,
  });

  final LessonUnitBundle bundle;
  final bool isCompleted;
  final VoidCallback onCompleteUnit;
  final ValueChanged<WrongQuestionItem> onWrongQuiz;

  @override
  ConsumerState<StoryUnitView> createState() => _StoryUnitViewState();
}

class _StoryUnitViewState extends ConsumerState<StoryUnitView> {
  int _lineIdx = 0;
  bool _paused = false;
  bool _showQuiz = false;
  String? _quizFeedback;
  bool _quizPassed = false;
  Timer? _autoAdvanceTimer;

  @override
  void initState() {
    super.initState();
    _startAutoAdvance();
  }

  @override
  void dispose() {
    _autoAdvanceTimer?.cancel();
    super.dispose();
  }

  void _startAutoAdvance() {
    _autoAdvanceTimer?.cancel();
    _autoAdvanceTimer = Timer.periodic(const Duration(seconds: 4), (t) {
      if (!mounted || _paused || _showQuiz) return;
      if (_lineIdx + 1 < widget.bundle.storyScenes.length) {
        setState(() => _lineIdx++);
      } else {
        setState(() => _showQuiz = true);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final scenes = widget.bundle.storyScenes;
    final current = scenes[_lineIdx];
    final speakerChar = current.speaker == 'luna' ? CharacterId.luna : CharacterId.milo;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          flex: 7,
          child: Container(
            key: const Key('unit_stage_story'),
            decoration: BoxDecoration(
              color: current.backdropColor,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: _blueMain, width: 3),
            ),
            child: Column(
              children: [
                AdaptiveLessonTitleBanner(
                  title: widget.bundle.displayTitle,
                  subtitle: '${widget.bundle.storyTitle} · ${current.sceneName}',
                ),
                Expanded(
                  child: _showQuiz
                      ? _buildQuizView()
                      : Padding(
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(current.sceneEmoji, style: const TextStyle(fontSize: 56)),
                                  const SizedBox(width: 20),
                                  Character3DView(
                                    character: speakerChar,
                                    mood: _lineIdx % 2 == 0
                                        ? CharacterMood.happy
                                        : CharacterMood.encourage,
                                    size: 132,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                                decoration: BoxDecoration(
                                  color: _amberStar,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  '✨ 重点词高亮：${current.highlightWord}',
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w900,
                                    color: _inkDark,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              InkWell(
                                onTap: () => WordSpeaker.speak(
                                  current.highlightWord,
                                  characterId: current.speaker,
                                ),
                                child: Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: Colors.black87,
                                    borderRadius: BorderRadius.circular(18),
                                  ),
                                  child: Column(
                                    children: [
                                      Text(
                                        current.en,
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 20,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        current.zh,
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                          color: Color(0xFFFFE082),
                                          fontSize: 15,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                              Wrap(
                                spacing: 10,
                                children: [
                                  OutlinedButton.icon(
                                    onPressed: _lineIdx > 0
                                        ? () => setState(() => _lineIdx--)
                                        : null,
                                    icon: const Icon(Icons.skip_previous),
                                    label: const Text('上一句'),
                                  ),
                                  ElevatedButton.icon(
                                    onPressed: () => setState(() => _paused = !_paused),
                                    icon: Icon(_paused ? Icons.play_arrow : Icons.pause),
                                    label: Text(_paused ? '继续' : '暂停'),
                                  ),
                                  ElevatedButton.icon(
                                    key: const Key('story_next_or_quiz_btn'),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: _orangeMain,
                                      foregroundColor: Colors.white,
                                    ),
                                    onPressed: () {
                                      if (_lineIdx + 1 < scenes.length) {
                                        setState(() => _lineIdx++);
                                      } else {
                                        setState(() => _showQuiz = true);
                                      }
                                    },
                                    icon: const Icon(Icons.skip_next),
                                    label: Text(_lineIdx + 1 < scenes.length ? '下一句' : '故事理解题'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          flex: 4,
          child: _RightUnitPanel(
            title: '📖 本单元：情景故事',
            goal: '看懂 4 场景对话故事，完成理解小题',
            isCompleted: widget.isCompleted,
            onComplete: widget.onCompleteUnit,
            child: ListView.separated(
              itemCount: scenes.length,
              separatorBuilder: (_, __) => const SizedBox(height: 6),
              itemBuilder: (_, i) {
                final s = scenes[i];
                final active = i == _lineIdx && !_showQuiz;
                return InkWell(
                  onTap: () {
                    setState(() {
                      _showQuiz = false;
                      _lineIdx = i;
                    });
                    WordSpeaker.speak(s.highlightWord, characterId: s.speaker);
                  },
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: active ? const Color(0xFFE1F5FE) : const Color(0xFFF5F5F5),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: active ? _blueMain : Colors.transparent, width: 2),
                    ),
                    child: Text(
                      '${s.sceneEmoji} ${s.en}\n${s.zh}',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildQuizView() {
    final quiz = widget.bundle.storyQuiz;
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            quiz.promptZh,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: _inkDark),
          ),
          const SizedBox(height: 10),
          ElevatedButton.icon(
            onPressed: () => WordSpeaker.speak(quiz.audioWord, characterId: 'milo'),
            icon: const Icon(Icons.volume_up),
            label: const Text('听故事提示音', style: TextStyle(fontSize: 17)),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 14,
            runSpacing: 12,
            children: quiz.choices.map((c) {
              return ElevatedButton(
                key: Key('story_quiz_${c.id}'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: _inkDark,
                  minimumSize: const Size(120, 64),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                    side: const BorderSide(color: _blueMain, width: 2),
                  ),
                ),
                onPressed: () {
                  if (c.isCorrect) {
                    setState(() {
                      _quizPassed = true;
                      _quizFeedback = '⭐ 太棒了！理解正确！';
                    });
                    widget.onCompleteUnit();
                  } else {
                    widget.onWrongQuiz(
                      WrongQuestionItem(
                        questionTitle: quiz.promptZh,
                        yourAnswer: c.zh,
                        correctAnswer: quiz.choices.firstWhere((e) => e.isCorrect).zh,
                        category: '听辨错',
                      ),
                    );
                    setState(() => _quizFeedback = '再听一遍试试哦！（已记入听辨错题本）');
                  }
                },
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(c.emoji, style: const TextStyle(fontSize: 30)),
                    Text(c.zh, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                  ],
                ),
              );
            }).toList(),
          ),
          if (_quizFeedback != null) ...[
            const SizedBox(height: 12),
            Text(
              _quizFeedback!,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: _quizPassed ? const Color(0xFF2E7D32) : const Color(0xFFD84315),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Unit 3: 8-word carousel (4 core + 4 extension), phonetic for 9-12, Practice Encouragement Score.
class WordsUnitView extends ConsumerStatefulWidget {
  const WordsUnitView({
    super.key,
    required this.bundle,
    required this.isCompleted,
    required this.onCompleteUnit,
    required this.onScoreEarned,
  });

  final LessonUnitBundle bundle;
  final bool isCompleted;
  final VoidCallback onCompleteUnit;
  final ValueChanged<int> onScoreEarned;

  @override
  ConsumerState<WordsUnitView> createState() => _WordsUnitViewState();
}

class _WordsUnitViewState extends ConsumerState<WordsUnitView> {
  int _wordIdx = 0;
  String? _practiceMsg;

  @override
  Widget build(BuildContext context) {
    final curriculum = L1Curriculum.forLesson(widget.bundle.lessonId);
    final words = curriculum.allWords;
    final current = words[_wordIdx];
    final meta = widget.bundle.wordMeta[current.word.toLowerCase()];
    final settings = ref.watch(appSettingsProvider);
    final album = ref.watch(wordAlbumProvider);
    final charId = ref.watch(characterProvider).idString;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          flex: 7,
          child: Container(
            key: const Key('unit_stage_words'),
            decoration: BoxDecoration(
              color: current.color,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: _orangeMain, width: 3),
            ),
            child: Column(
              children: [
                AdaptiveLessonTitleBanner(
                  title: widget.bundle.displayTitle,
                  subtitle: '单词大卡 (${_wordIdx + 1}/${words.length}) · ${current.isExtension ? '拓展词（点读即可）' : '核心词（必跟读）'}',
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        InkWell(
                          onTap: () => WordSpeaker.speak(current.word, characterId: charId),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(26),
                              border: Border.all(color: _amberStar, width: 2.5),
                            ),
                            child: Column(
                              children: [
                                Text(current.emoji, style: const TextStyle(fontSize: 60)),
                                const SizedBox(height: 6),
                                Text(
                                  current.word,
                                  style: const TextStyle(
                                    fontSize: 32,
                                    fontWeight: FontWeight.w900,
                                    color: _inkDark,
                                  ),
                                ),
                                if (!settings.isYounger && meta != null)
                                  Text(
                                    meta.phonetic,
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF1565C0),
                                    ),
                                  ),
                                const SizedBox(height: 4),
                                Text(
                                  current.zh,
                                  style: const TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFFE65100),
                                  ),
                                ),
                                if (meta != null) ...[
                                  const SizedBox(height: 6),
                                  Text(
                                    '${meta.exampleEn}（${meta.exampleZh}）',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(fontSize: 15, color: Color(0xFF4E342E)),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 12,
                          children: [
                            ElevatedButton.icon(
                              onPressed: () => WordSpeaker.speak(current.word, characterId: charId),
                              icon: const Icon(Icons.volume_up),
                              label: const Text('点图听发音', style: TextStyle(fontSize: 17)),
                            ),
                            ElevatedButton.icon(
                              key: const Key('words_follow_read_btn'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _orangeMain,
                                foregroundColor: Colors.white,
                              ),
                              onPressed: () {
                                const mockScore = 88;
                                widget.onScoreEarned(mockScore);
                                ref.read(wordAlbumProvider.notifier).collectWord(
                                      widget.bundle.lessonId,
                                      current.word,
                                    );
                                setState(() {
                                  _practiceMsg = '⭐ $mockScore 分（练习鼓励分 · Mock）发音很清晰，继续保持！';
                                });
                                if (_wordIdx == words.length - 1) {
                                  widget.onCompleteUnit();
                                }
                              },
                              icon: const Icon(Icons.mic),
                              label: const Text('🎤 跟读练习', style: TextStyle(fontSize: 17)),
                            ),
                          ],
                        ),
                        if (_practiceMsg != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            _practiceMsg!,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF2E7D32),
                            ),
                          ),
                        ],
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            OutlinedButton(
                              onPressed: _wordIdx > 0
                                  ? () => setState(() {
                                        _wordIdx--;
                                        _practiceMsg = null;
                                      })
                                  : null,
                              child: const Text('上一张'),
                            ),
                            const SizedBox(width: 12),
                            for (var i = 0; i < words.length; i++)
                              Container(
                                margin: const EdgeInsets.symmetric(horizontal: 3),
                                width: i == _wordIdx ? 16 : 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: i == _wordIdx ? _orangeMain : Colors.black26,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                            const SizedBox(width: 12),
                            ElevatedButton(
                              onPressed: () {
                                if (_wordIdx + 1 < words.length) {
                                  setState(() {
                                    _wordIdx++;
                                    _practiceMsg = null;
                                  });
                                } else {
                                  widget.onCompleteUnit();
                                }
                              },
                              child: Text(_wordIdx + 1 < words.length ? '下一张' : '完成单词学习'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          flex: 4,
          child: _RightUnitPanel(
            title: '🔤 本单元：8 词精讲',
            goal: '4 核心词必跟读 + 4 拓展词认读',
            isCompleted: widget.isCompleted,
            onComplete: widget.onCompleteUnit,
            child: ListView.separated(
              itemCount: words.length,
              separatorBuilder: (_, __) => const SizedBox(height: 6),
              itemBuilder: (_, i) {
                final w = words[i];
                final active = i == _wordIdx;
                final mastery = album.masteryOf(widget.bundle.lessonId, w.word);
                return InkWell(
                  onTap: () => setState(() {
                    _wordIdx = i;
                    _practiceMsg = null;
                  }),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: active ? const Color(0xFFFFF8E1) : const Color(0xFFF5F5F5),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: active ? _orangeMain : Colors.transparent, width: 2),
                    ),
                    child: Row(
                      children: [
                        Text(w.emoji, style: const TextStyle(fontSize: 20)),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${w.word} · ${w.zh}',
                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                          ),
                        ),
                        Text(
                          '${w.isExtension ? '拓展' : '核心'} · ${mastery.zhLabel}',
                          style: const TextStyle(fontSize: 12, color: Color(0xFF5D4037)),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

/// Unit 4: Guided 4-round dialogue with 3D teacher, choices + hold-to-speak.
class TalkUnitView extends ConsumerStatefulWidget {
  const TalkUnitView({
    super.key,
    required this.bundle,
    required this.isCompleted,
    required this.onCompleteUnit,
  });

  final LessonUnitBundle bundle;
  final bool isCompleted;
  final VoidCallback onCompleteUnit;

  @override
  ConsumerState<TalkUnitView> createState() => _TalkUnitViewState();
}

class _TalkUnitViewState extends ConsumerState<TalkUnitView> {
  int _turnIdx = 0;
  String? _hintMsg;

  @override
  Widget build(BuildContext context) {
    final turns = widget.bundle.talkTurns;
    final turn = turns[_turnIdx];
    final charState = ref.watch(characterProvider);
    final curriculum = L1Curriculum.forLesson(widget.bundle.lessonId);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          flex: 7,
          child: Container(
            key: const Key('unit_stage_talk'),
            decoration: BoxDecoration(
              color: const Color(0xFFF3E5F5),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: const Color(0xFFAB47BC), width: 3),
            ),
            child: Column(
              children: [
                AdaptiveLessonTitleBanner(
                  title: widget.bundle.displayTitle,
                  subtitle: '情景对话 · 第 ${_turnIdx + 1}/${turns.length} 轮',
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Character3DView(
                              character: charState.selected,
                              mood: charState.mood,
                              size: 136,
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(color: const Color(0xFFCE93D8), width: 2),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      turn.teacherEn,
                                      style: const TextStyle(
                                        fontSize: 19,
                                        fontWeight: FontWeight.w900,
                                        color: _inkDark,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      turn.teacherZh,
                                      style: const TextStyle(
                                        fontSize: 15,
                                        color: Color(0xFF5D4037),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Wrap(
                          spacing: 12,
                          runSpacing: 10,
                          children: [
                            for (final ch in turn.choices)
                              ElevatedButton.icon(
                                key: Key('talk_choice_${ch.isCorrect ? 'ok' : 'no'}'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.white,
                                  foregroundColor: _inkDark,
                                  minimumSize: const Size(200, 56),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(18),
                                    side: const BorderSide(color: _blueMain, width: 2),
                                  ),
                                ),
                                onPressed: () {
                                  if (ch.isCorrect) {
                                    ref.read(characterProvider.notifier).setMood(CharacterMood.happy);
                                    if (_turnIdx + 1 < turns.length) {
                                      setState(() {
                                        _turnIdx++;
                                        _hintMsg = '⭐ 太棒了！进入下一轮对话！';
                                      });
                                    } else {
                                      setState(() => _hintMsg = '🎉 4 轮对话全部通关！');
                                      widget.onCompleteUnit();
                                    }
                                  } else {
                                    ref.read(characterProvider.notifier).setMood(CharacterMood.encourage);
                                    setState(() => _hintMsg = '再试一次哦：${turn.hintZh}');
                                  }
                                },
                                icon: Text(ch.emoji, style: const TextStyle(fontSize: 22)),
                                label: Text(ch.label, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        ElevatedButton.icon(
                          key: const Key('talk_voice_reply_btn'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFAB47BC),
                            foregroundColor: Colors.white,
                            minimumSize: const Size(220, 56),
                          ),
                          onPressed: () {
                            WordSpeaker.speak('sun', characterId: charState.idString);
                            if (_turnIdx + 1 < turns.length) {
                              setState(() {
                                _turnIdx++;
                                _hintMsg = '🎤 开口很棒（练习鼓励分 90 分）！';
                              });
                            } else {
                              setState(() => _hintMsg = '🎉 语音对话全部通关！');
                              widget.onCompleteUnit();
                            }
                          },
                          icon: const Icon(Icons.mic, size: 26),
                          label: const Text('🎤 语音回答这一句', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                        ),
                        if (_hintMsg != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            _hintMsg!,
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF6A1B9A)),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          flex: 4,
          child: _RightUnitPanel(
            title: '💬 本单元：引导对话',
            goal: '完成 4 轮情景问答，练会核心句型',
            isCompleted: widget.isCompleted,
            onComplete: widget.onCompleteUnit,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '对话进度：${_turnIdx + 1} / ${turns.length} 轮',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Color(0xFF6A1B9A)),
                ),
                const SizedBox(height: 10),
                const Text('本课句型提示卡：', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                for (final pat in curriculum.patterns)
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF3E5F5),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(pat, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Unit 5: Lesson-specific mini-game (ListenPick / DragOrder / WordMatch / SpotDiff / SpellPuzzle / PetFeed).
class GameUnitView extends ConsumerStatefulWidget {
  const GameUnitView({
    super.key,
    required this.bundle,
    required this.isCompleted,
    required this.onCompleteUnit,
    required this.onWrongGame,
  });

  final LessonUnitBundle bundle;
  final bool isCompleted;
  final VoidCallback onCompleteUnit;
  final ValueChanged<WrongQuestionItem> onWrongGame;

  @override
  ConsumerState<GameUnitView> createState() => _GameUnitViewState();
}

class _GameUnitViewState extends ConsumerState<GameUnitView> {
  int _round = 0;
  int _score = 0;
  int _combo = 0;
  int _secondsLeft = 180;
  String? _statusMsg;
  Timer? _countdown;

  @override
  void initState() {
    super.initState();
    _countdown = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_secondsLeft > 0) {
        setState(() => _secondsLeft--);
      }
    });
  }

  @override
  void dispose() {
    _countdown?.cancel();
    super.dispose();
  }

  void _onPickToken(({String token, String zh, String emoji}) item) {
    final target = widget.bundle.gameOrderedTokens[_round];
    if (item.token == target.token) {
      _combo++;
      _score += _combo >= 3 ? 35 : 25;
      if (_round + 1 < widget.bundle.gameOrderedTokens.length) {
        setState(() {
          _round++;
          _statusMsg = _combo >= 3 ? '🔥 Combo x$_combo！太厉害了！' : '⭐ 答对啦！继续下一关！';
        });
      } else {
        setState(() => _statusMsg = '🏆 全部通关！本局得分 $_score 分！');
        ref.read(starLedgerProvider.notifier).earnGameStars(
              score: _score,
              stars: _score >= 90 ? 3 : (_score >= 60 ? 2 : 1),
            );
        widget.onCompleteUnit();
      }
    } else {
      _combo = 0;
      widget.onWrongGame(
        WrongQuestionItem(
          questionTitle: '${widget.bundle.gameTitle}：找 ${target.zh}',
          yourAnswer: item.zh,
          correctAnswer: '${target.token} (${target.zh})',
          category: '听辨错',
        ),
      );
      setState(() => _statusMsg = '再听一遍试试哦！（错题已分类记录）');
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = widget.bundle.gameOrderedTokens;
    final target = tokens[_round];
    final charId = ref.watch(characterProvider).idString;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          flex: 7,
          child: Container(
            key: const Key('unit_stage_game'),
            decoration: BoxDecoration(
              color: const Color(0xFFE8F5E9),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: const Color(0xFF66BB6A), width: 3),
            ),
            child: Column(
              children: [
                AdaptiveLessonTitleBanner(
                  title: widget.bundle.displayTitle,
                  subtitle: '${widget.bundle.gameTitle} · ${widget.bundle.gameRuleZh}',
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        ElevatedButton.icon(
                          onPressed: () => WordSpeaker.speak(target.token, characterId: charId),
                          icon: const Icon(Icons.volume_up),
                          label: Text(
                            widget.bundle.gameKind == LessonGameKind.dragOrder
                                ? '第 ${_round + 1} 步：请选出「${target.zh}」'
                                : '🔊 听语音找目标（第 ${_round + 1}/${tokens.length} 关）',
                            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                          ),
                        ),
                        const SizedBox(height: 18),
                        Wrap(
                          spacing: 14,
                          runSpacing: 14,
                          children: tokens.map((t) {
                            return ElevatedButton(
                              key: Key('game_token_${t.token}'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.white,
                                foregroundColor: _inkDark,
                                minimumSize: const Size(140, 86),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(20),
                                  side: const BorderSide(color: Color(0xFF66BB6A), width: 2.5),
                                ),
                              ),
                              onPressed: () => _onPickToken(t),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(t.emoji, style: const TextStyle(fontSize: 34)),
                                  const SizedBox(height: 4),
                                  Text(t.zh, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
                                ],
                              ),
                            );
                          }).toList(),
                        ),
                        if (_statusMsg != null) ...[
                          const SizedBox(height: 14),
                          Text(
                            _statusMsg!,
                            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Color(0xFF2E7D32)),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          flex: 4,
          child: _RightUnitPanel(
            title: '🎮 本单元：专属闯关',
            goal: widget.bundle.gameRuleZh,
            isCompleted: widget.isCompleted,
            onComplete: widget.onCompleteUnit,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('🏆 当前得分：$_score 分', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                const SizedBox(height: 8),
                Text('🔥 连对 Combo：x$_combo', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: _orangeMain)),
                const SizedBox(height: 8),
                Text('⏱️ 剩余时间：$_secondsLeft 秒', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _RightUnitPanel extends StatelessWidget {
  const _RightUnitPanel({
    required this.title,
    required this.goal,
    required this.isCompleted,
    required this.onComplete,
    required this.child,
  });

  final String title;
  final String goal;
  final bool isCompleted;
  final VoidCallback onComplete;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFFFCA28), width: 2.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: _inkDark),
                ),
              ),
              if (isCompleted)
                const Icon(Icons.check_circle, color: Color(0xFF4CAF50), size: 26),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '目标：$goal',
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF6D4C41)),
          ),
          const SizedBox(height: 10),
          Expanded(child: child),
          const SizedBox(height: 8),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: isCompleted ? const Color(0xFF66BB6A) : _amberStar,
              foregroundColor: isCompleted ? Colors.white : _inkDark,
              minimumSize: const Size(double.infinity, 48),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            ),
            onPressed: onComplete,
            child: Text(
              isCompleted ? '✅ 本单元已完成' : '完成本单元，进入下一步 ➡',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
            ),
          ),
        ],
      ),
    );
  }
}
