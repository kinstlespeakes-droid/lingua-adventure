import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/storage/star_ledger_service.dart';
import '../character/character_provider.dart';
import '../lesson/l1_curriculum_data.dart';
import '../lesson/word_speaker.dart';
import '../quests/daily_quests_service.dart';
import 'word_album_service.dart';

/// Kid-friendly Word Album grouped by L1_01 - L1_12 (4 cards per lesson).
class WordAlbumPage extends ConsumerStatefulWidget {
  const WordAlbumPage({super.key});

  @override
  ConsumerState<WordAlbumPage> createState() => _WordAlbumPageState();
}

class _WordAlbumPageState extends ConsumerState<WordAlbumPage> {
  final Set<String> _flippedCards = {};

  Future<void> _onTapCard(String lessonId, L1WordSpec spec) async {
    final key = '$lessonId:${spec.word}';
    setState(() {
      if (_flippedCards.contains(key)) {
        _flippedCards.remove(key);
      } else {
        _flippedCards.add(key);
      }
    });

    final activeChar = ref.read(characterProvider);
    WordSpeaker.speak(spec.word, characterId: activeChar.idString);

    await ref
        .read(dailyQuestsProvider.notifier)
        .recordAction(DailyQuestType.reviewAlbum3);
    await ref
        .read(wordAlbumProvider.notifier)
        .recordReview(lessonId, spec.word, correct: true);
  }

  @override
  Widget build(BuildContext context) {
    final album = ref.watch(wordAlbumProvider);
    final ledger = ref.watch(starLedgerProvider);

    return Scaffold(
      backgroundColor: const Color(0xFFFFF8E8),
      appBar: AppBar(
        backgroundColor: const Color(0xFFFFE082),
        elevation: 0,
        title: const Text(
          '📖 我的单词收藏册',
          style: TextStyle(
            color: Color(0xFF2D2318),
            fontSize: 22,
            fontWeight: FontWeight.w900,
          ),
        ),
        iconTheme: const IconThemeData(color: Color(0xFF2D2318)),
        actions: [
          Container(
            margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              children: [
                Text(
                  '已集齐 ${album.totalCollected}/${album.totalPossible} 词',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF4E342E),
                  ),
                ),
                if (ledger.crownBadges > 0) ...[
                  const SizedBox(width: 8),
                  const Text('👑', style: TextStyle(fontSize: 20)),
                ],
              ],
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: const Color(0xFFFFCA28), width: 2),
              ),
              child: Text(
                '💡 点击卡片翻面看中文并听发音！集满一课 4 个词自动奖 ⭐ 1 颗星，集满 12 课获得 👑 小皇冠徽章（已集满 ${album.fullLessonIds.length}/12 课）。',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF4E342E),
                ),
              ),
            ),
            const SizedBox(height: 18),
            ...L1Curriculum.byLessonId.entries.map((entry) {
              final lessonId = entry.key;
              final curriculum = entry.value;
              final isFull = album.fullLessonIds.contains(lessonId);

              return Container(
                margin: const EdgeInsets.only(bottom: 18),
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: isFull
                        ? const Color(0xFFFFCA28)
                        : const Color(0xFFE0E0E0),
                    width: isFull ? 3 : 2,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                curriculum.zhTitle,
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w900,
                                  color: Color(0xFF2D2318),
                                ),
                              ),
                              Text(
                                curriculum.cambridgeStandard,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF795548),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: isFull
                                ? const Color(0xFFFFF8E1)
                                : const Color(0xFFF5F5F5),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            isFull ? '⭐ 已集满 +1星' : '学完自动点亮',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: isFull
                                  ? const Color(0xFFE65100)
                                  : const Color(0xFF757575),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 14,
                      runSpacing: 14,
                      children: curriculum.allWords.map((spec) {
                        final unlocked = album.hasWord(lessonId, spec.word);
                        final flipped =
                            _flippedCards.contains('$lessonId:${spec.word}');
                        final mastery = album.masteryOf(lessonId, spec.word);

                        return GestureDetector(
                          key: Key('album_card_${lessonId}_${spec.word}'),
                          onTap: unlocked
                              ? () => _onTapCard(lessonId, spec)
                              : null,
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            width: 170,
                            constraints: const BoxConstraints(minHeight: 184),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: !unlocked
                                  ? const Color(0xFFEEEEEE)
                                  : (flipped
                                      ? const Color(0xFFFFF8E1)
                                      : spec.color),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: unlocked
                                    ? const Color(0xFFFFB74D)
                                    : const Color(0xFFBDBDBD),
                                width: 2,
                              ),
                            ),
                            child: !unlocked
                                ? Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Opacity(
                                        opacity: 0.25,
                                        child: Text(
                                          spec.emoji,
                                          style: const TextStyle(fontSize: 38),
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      const Text(
                                        '待点亮',
                                        style: TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.w700,
                                          color: Color(0xFF9E9E9E),
                                        ),
                                      ),
                                    ],
                                  )
                                : Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: spec.isExtension
                                                  ? const Color(0xFFE0F7FA)
                                                  : const Color(0xFFFFECB3),
                                              borderRadius: BorderRadius.circular(8),
                                            ),
                                            child: Text(
                                              spec.isExtension ? '拓展' : '核心',
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w800,
                                                color: spec.isExtension
                                                    ? const Color(0xFF006064)
                                                    : const Color(0xFFE65100),
                                              ),
                                            ),
                                          ),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: mastery == WordMasteryStatus.mastered
                                                  ? const Color(0xFFC8E6C9)
                                                  : (mastery == WordMasteryStatus.reviewing
                                                      ? const Color(0xFFBBDEFB)
                                                      : Colors.white),
                                              borderRadius: BorderRadius.circular(8),
                                            ),
                                            child: Text(
                                              mastery.zhLabel,
                                              style: const TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w800,
                                                color: Color(0xFF2D2318),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        spec.emoji,
                                        style: const TextStyle(fontSize: 32),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        flipped ? spec.zh : spec.word,
                                        style: const TextStyle(
                                          fontSize: 19,
                                          fontWeight: FontWeight.w900,
                                          color: Color(0xFF2D2318),
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        flipped ? '🔊 复习+1' : '点我翻面',
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: Color(0xFF6D4C41),
                                        ),
                                      ),
                                    ],
                                  ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}
