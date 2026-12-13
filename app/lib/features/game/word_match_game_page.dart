import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/storage/star_ledger_service.dart';
import '../character/character_3d_view.dart';
import '../character/character_provider.dart';
import '../lesson/l1_curriculum_data.dart';
import '../lesson/word_speaker.dart';
import '../quests/daily_quests_service.dart';

/// Listen-and-match Word Match-3 game supporting per-lesson L1_01 - L1_12 vocab (<= 180s).
class WordMatchGamePanel extends ConsumerStatefulWidget {
  const WordMatchGamePanel({
    super.key,
    required this.onBackToLearn,
    this.initialLessonId = 'L1_02',
  });

  final VoidCallback onBackToLearn;
  final String initialLessonId;

  @override
  ConsumerState<WordMatchGamePanel> createState() => _WordMatchGamePanelState();
}

class _WordMatchGamePanelState extends ConsumerState<WordMatchGamePanel> {
  static const int _maxDurationSec = 180;
  static const Color _orangeMain = Color(0xFFFF7043);
  static const Color _blueMain = Color(0xFF29B6F6);
  static const Color _greenMain = Color(0xFF66BB6A);
  static const Color _amberStar = Color(0xFFFFCA28);
  static const Color _inkDark = Color(0xFF2D2318);

  late String _lessonId;
  late List<String> _roundQueue;
  int _queueIndex = 0;
  int _remainingSeconds = _maxDurationSec;
  int _score = 0;
  int _combo = 0;
  int _matchStreakForTriple = 0;
  int _earnedStars = 0;
  bool _isFinished = false;
  String? _bannerMessage;
  Timer? _countdownTimer;

  L1LessonCurriculum get _curriculum => L1Curriculum.forLesson(_lessonId);

  @override
  void initState() {
    super.initState();
    _lessonId = widget.initialLessonId;
    _startNewGame(speakFirst: true);
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    super.dispose();
  }

  Future<void> _speakTargetWord(String word) async {
    final charId = ref.read(characterProvider).idString;
    String? audioUrl;
    try {
      final ttsResp = await ref.read(apiClientProvider).synthesizeTTS(
            characterId: charId,
            text: word,
          );
      audioUrl = ttsResp['audio_url'] as String?;
    } catch (_) {}
    WordSpeaker.speak(word, characterId: charId, audioUrl: audioUrl);
  }

  void _startNewGame({bool speakFirst = false}) {
    _countdownTimer?.cancel();
    final words = _curriculum.words;
    _roundQueue = [
      words[0].word,
      words[1].word,
      words[2].word,
      words[3].word,
      words[0].word,
      words[1].word,
    ];
    _queueIndex = 0;
    _remainingSeconds = _maxDurationSec;
    _score = 0;
    _combo = 0;
    _matchStreakForTriple = 0;
    _earnedStars = 0;
    _isFinished = false;
    _bannerMessage = '听发音，点选对应的中文卡片！';

    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _isFinished) {
        return;
      }
      if (_remainingSeconds <= 1) {
        _finishGame();
      } else {
        setState(() => _remainingSeconds--);
      }
    });

    if (speakFirst) {
      _speakTargetWord(_roundQueue.first);
    }
  }

  String get _targetWord => _queueIndex < _roundQueue.length
      ? _roundQueue[_queueIndex]
      : _curriculum.words.first.word;

  void _handleCardTap(L1WordSpec card) {
    if (_isFinished) {
      return;
    }

    if (card.word == _targetWord) {
      final nextCombo = _combo + 1;
      final nextTriple = _matchStreakForTriple + 1;
      var gained = 20 + (nextCombo >= 2 ? nextCombo * 5 : 0);
      var msg = nextCombo >= 2 ? '🔥 Combo x$nextCombo！+$gained 分' : '✨ 消除成功！+$gained 分';

      if (nextTriple >= 3) {
        gained += 30;
        msg = '🎉 3连消触发额外加分！Combo x$nextCombo (+$gained 分)';
      }

      setState(() {
        _score += gained;
        _combo = nextCombo;
        _matchStreakForTriple = nextTriple >= 3 ? 0 : nextTriple;
        _bannerMessage = msg;
        _queueIndex++;
      });
      ref.read(characterProvider.notifier).setMood(CharacterMood.happy);

      if (_queueIndex >= _roundQueue.length) {
        _finishGame();
      } else {
        _speakTargetWord(_targetWord);
      }
    } else {
      setState(() {
        _combo = 0;
        _matchStreakForTriple = 0;
        _bannerMessage = '再听一遍试试看哦~';
      });
      ref.read(characterProvider.notifier).setMood(CharacterMood.correct);
      _speakTargetWord(_targetWord);
    }
  }

  Future<void> _finishGame() async {
    _countdownTimer?.cancel();
    final stars = _score >= 120 ? 3 : (_score >= 60 ? 2 : 1);
    final rewarded = await ref
        .read(starLedgerProvider.notifier)
        .earnGameStars(stars: stars, score: _score);
    await ref
        .read(dailyQuestsProvider.notifier)
        .recordAction(DailyQuestType.playGame1);
    if (!mounted) {
      return;
    }
    setState(() {
      _isFinished = true;
      _earnedStars = rewarded ? stars : 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final charState = ref.watch(characterProvider);
    if (_isFinished) {
      return _buildFinishDialogCard();
    }

    final mins = (_remainingSeconds ~/ 60).toString().padLeft(2, '0');
    final secs = (_remainingSeconds % 60).toString().padLeft(2, '0');

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFAB47BC), Color(0xFF7B1FA2)],
              ),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Row(
              children: [
                Character3DView(
                  character: charState.selected,
                  mood: charState.mood,
                  size: 48,
                ),
                const SizedBox(width: 10),
                const Text(
                  '🎮 单词消消乐',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      key: const Key('game_lesson_selector'),
                      value: _lessonId,
                      dropdownColor: const Color(0xFF7B1FA2),
                      iconEnabledColor: Colors.white,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                      items: [
                        for (final entry in L1Curriculum.byLessonId.entries)
                          DropdownMenuItem(
                            value: entry.key,
                            child: Text(entry.value.zhTitle),
                          ),
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          setState(() => _lessonId = val);
                          _startNewGame(speakFirst: true);
                        }
                      },
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: ElevatedButton.icon(
                    key: const Key('game_speak_target'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _amberStar,
                      foregroundColor: _inkDark,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                    ),
                    onPressed: () => _speakTargetWord(_targetWord),
                    icon: const Icon(Icons.volume_up_rounded, size: 22),
                    label: Text(
                      '听音找词 (${charState.selected == CharacterId.luna ? "Luna 女声" : "Milo 男声"})',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                if (_combo >= 2)
                  Container(
                    key: const Key('game_combo_badge'),
                    margin: const EdgeInsets.only(right: 10),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: _orangeMain,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Text(
                      'Combo x$_combo',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                  ),
                Text(
                  '得分 $_score  |  ⏱ $mins:$secs',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(
            _bannerMessage ?? '',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: Color(0xFFE65100),
            ),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: GridView.count(
              crossAxisCount: 2,
              mainAxisSpacing: 14,
              crossAxisSpacing: 14,
              childAspectRatio: 2.5,
              children: [
                for (final card in _curriculum.words)
                  InkWell(
                    key: Key('game_card_${card.word}'),
                    borderRadius: BorderRadius.circular(24),
                    onTap: () => _handleCardTap(card),
                    child: Container(
                      decoration: BoxDecoration(
                        color: card.color,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: _blueMain, width: 2.5),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x18000000),
                            blurRadius: 8,
                            offset: Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(card.emoji, style: const TextStyle(fontSize: 48)),
                          const SizedBox(width: 16),
                          Text(
                            card.zh,
                            style: const TextStyle(
                              fontSize: 28,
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
          ),
        ],
      ),
    );
  }

  Widget _buildFinishDialogCard() {
    return Center(
      child: Container(
        key: const Key('game_summary_card'),
        constraints: const BoxConstraints(maxWidth: 520),
        padding: const EdgeInsets.all(28),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: _greenMain, width: 3),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('🏆', style: TextStyle(fontSize: 54)),
            const SizedBox(height: 8),
            const Text(
              '消消乐通关啦！',
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w900,
                color: _inkDark,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              '本局得分：$_score 分   ·   奖励 ⭐ $_earnedStars 颗星星',
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: Color(0xFFE65100),
              ),
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 22,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                  onPressed: () => setState(() => _startNewGame(speakFirst: true)),
                  child: const Text('再玩一局', style: TextStyle(fontSize: 18)),
                ),
                const SizedBox(width: 14),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _orangeMain,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                  onPressed: widget.onBackToLearn,
                  child: const Text('回到学习', style: TextStyle(fontSize: 18)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
