import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/storage/homework_storage_service.dart';
import '../character/character_avatar.dart';
import '../character/character_provider.dart';
import '../lesson/word_speaker.dart';

class _GameWordCard {
  const _GameWordCard({
    required this.id,
    required this.word,
    required this.zh,
    required this.emoji,
    required this.color,
  });

  final String id;
  final String word;
  final String zh;
  final String emoji;
  final Color color;
}

/// Listen-and-match Word Match-3 game using L1_02's 4 core words (<= 180s).
class WordMatchGamePanel extends ConsumerStatefulWidget {
  const WordMatchGamePanel({
    super.key,
    required this.onBackToLearn,
  });

  final VoidCallback onBackToLearn;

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

  static const List<_GameWordCard> _baseWords = [
    _GameWordCard(
      id: 'sun',
      word: 'sun',
      zh: '太阳',
      emoji: '☀️',
      color: Color(0xFFFFF3E0),
    ),
    _GameWordCard(
      id: 'morning',
      word: 'morning',
      zh: '早上',
      emoji: '🌅',
      color: Color(0xFFE1F5FE),
    ),
    _GameWordCard(
      id: 'milk',
      word: 'milk',
      zh: '牛奶',
      emoji: '🥛',
      color: Color(0xFFE8F5E9),
    ),
    _GameWordCard(
      id: 'brush',
      word: 'brush',
      zh: '刷牙',
      emoji: '🪥',
      color: Color(0xFFF3E5F5),
    ),
  ];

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

  @override
  void initState() {
    super.initState();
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
    } catch (_) {
      // Fallback to deterministic backend static audio URL.
    }
    WordSpeaker.speak(word, characterId: charId, audioUrl: audioUrl);
  }

  void _startNewGame({bool speakFirst = false}) {
    _countdownTimer?.cancel();
    _roundQueue = [
      'sun',
      'morning',
      'milk',
      'brush',
      'sun',
      'morning',
    ];
    _queueIndex = 0;
    _remainingSeconds = _maxDurationSec;
    _score = 0;
    _combo = 0;
    _matchStreakForTriple = 0;
    _earnedStars = 0;
    _isFinished = false;
    _bannerMessage = '听发音，点选对应的单词卡片！';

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

  String get _targetWord =>
      _queueIndex < _roundQueue.length ? _roundQueue[_queueIndex] : 'sun';

  void _handleCardTap(_GameWordCard card) {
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
      _speakTargetWord(_targetWord);
    }
  }

  void _finishGame() {
    _countdownTimer?.cancel();
    final stars = _score >= 120 ? 3 : (_score >= 60 ? 2 : 1);
    setState(() {
      _isFinished = true;
      _earnedStars = stars;
    });
    ref.read(homeworkStateProvider.notifier).addBonusStars(stars);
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
          // Top Game HUD
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFAB47BC), Color(0xFF7B1FA2)],
              ),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Row(
              children: [
                CharacterAvatar(
                  character: charState.selected,
                  mood: charState.mood,
                  size: 40,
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
                const SizedBox(width: 12),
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
                      '听音找词 (${charState.selected == CharacterId.luna ? "Luna 女声" : "Milo 男声"} · $_targetWord)',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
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
          // 4 Big Colorful Word Cards Grid
          Expanded(
            child: GridView.count(
              crossAxisCount: 2,
              mainAxisSpacing: 14,
              crossAxisSpacing: 14,
              childAspectRatio: 2.5,
              children: [
                for (final card in _baseWords)
                  InkWell(
                    key: Key('game_card_${card.id}'),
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
                          Text(card.emoji, style: const TextStyle(fontSize: 44)),
                          const SizedBox(width: 16),
                          Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                card.word,
                                style: const TextStyle(
                                  fontSize: 26,
                                  fontWeight: FontWeight.w900,
                                  color: _inkDark,
                                ),
                              ),
                              Text(
                                card.zh,
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF5D4037),
                                ),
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
