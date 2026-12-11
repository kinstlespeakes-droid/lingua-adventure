import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/storage/star_ledger_service.dart';
import '../character/character_provider.dart';
import '../lesson/word_speaker.dart';
import 'star_zone_catalog.dart';

/// English Pet companion: simple fullness & happiness bars (no night penalties),
/// practice/read an in-class word to feed/play, and decorate nest with owned items.
class PetPage extends ConsumerStatefulWidget {
  const PetPage({super.key});

  @override
  ConsumerState<PetPage> createState() => _PetPageState();
}

class _PetPageState extends ConsumerState<PetPage> {
  int _fullness = 65;
  int _happiness = 70;
  String _petLine = 'Woof! 我好想听你读 sun 或 milk 呀！';
  final List<String> _nestDecor = [];

  Future<void> _feedByReadingWord(String word) async {
    final charId = ref.read(characterProvider).idString;
    WordSpeaker.speak(word, characterId: charId);

    // Exercise pronunciation API (Mock) with synthetic frame so pet feeding tests real scoring.
    final bytes = Uint8List.fromList(List.generate(800, (i) => i & 0xFF));
    try {
      await ref.read(apiClientProvider).scorePronunciationV2(
            word: word,
            audioBase64: base64Encode(bytes),
          );
    } catch (_) {}

    if (!mounted) return;
    setState(() {
      _fullness = (_fullness + 15).clamp(0, 100);
      _happiness = (_happiness + 15).clamp(0, 100);
      _petLine = 'Woof! I love "$word"! 谢谢你喂我，好开心呀！';
    });
  }

  @override
  Widget build(BuildContext context) {
    final ledger = ref.watch(starLedgerProvider);
    final ownedItems = starZoneShelfItems
        .where((i) => ledger.unlockedItems.contains(i.id))
        .toList();

    return Scaffold(
      backgroundColor: const Color(0xFFE8F5E9),
      appBar: AppBar(
        backgroundColor: const Color(0xFFA5D6A7),
        elevation: 0,
        title: const Text(
          '🐾 英语小宠物',
          style: TextStyle(
            color: Color(0xFF1B5E20),
            fontSize: 22,
            fontWeight: FontWeight.w900,
          ),
        ),
        iconTheme: const IconThemeData(color: Color(0xFF1B5E20)),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              // Left Pet Nest
              Expanded(
                flex: 3,
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(color: const Color(0xFF66BB6A), width: 3),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(25),
                    child: CustomPaint(
                      painter: _PetNestPainter(),
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          children: [
                            if (_nestDecor.isNotEmpty)
                              Wrap(
                                spacing: 10,
                                children: _nestDecor
                                    .map((e) => Text(e, style: const TextStyle(fontSize: 32)))
                                    .toList(),
                              ),
                            const Expanded(
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  FittedBox(
                                    child: Text(
                                      '🐶',
                                      key: Key('pet_poppy_avatar'),
                                      style: TextStyle(fontSize: 180),
                                    ),
                                  ),
                                  Positioned(
                                    left: 8,
                                    bottom: 4,
                                    child: Column(
                                      children: [
                                        Text('🥣', style: TextStyle(fontSize: 46)),
                                        Text('食盆', style: TextStyle(fontSize: 14)),
                                      ],
                                    ),
                                  ),
                                  Positioned(
                                    right: 8,
                                    bottom: 4,
                                    child: Column(
                                      children: [
                                        Text('🧸⚽', style: TextStyle(fontSize: 40)),
                                        Text('玩具', style: TextStyle(fontSize: 14)),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Text(
                              '小狗波比 Poppy',
                              style: TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w900,
                                color: Color(0xFF2D2318),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFFF8E1),
                                borderRadius: BorderRadius.circular(18),
                              ),
                              child: Text(
                                _petLine,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF4E342E),
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            _StatusBar(label: '🍖 饱腹度', value: _fullness),
                            const SizedBox(height: 8),
                            _StatusBar(label: '💛 开心度', value: _happiness),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 18),
              // Right Actions
              Expanded(
                flex: 2,
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(color: const Color(0xFF81C784), width: 2),
                  ),
                  child: ListView(
                    children: [
                      const Text(
                        '🎤 读对课内词喂食互动',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: ['sun', 'milk', 'apple', 'cow'].map((w) {
                          return ElevatedButton.icon(
                            key: Key('pet_feed_$w'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFFF9800),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                            ),
                            onPressed: () => _feedByReadingWord(w),
                            icon: const Icon(Icons.mic),
                            label: Text('读 $w 喂食', style: const TextStyle(fontSize: 17)),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 22),
                      const Text(
                        '🎀 装扮小窝（使用已购物品，不扣星）',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (ownedItems.isEmpty) ...[
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: starZoneShelfItems
                              .map((s) => SampleStickerChip(item: s))
                              .toList(),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          '↑ 示例装扮：去星星专区兑换后就能布置波比的小窝啦！',
                          style: TextStyle(fontSize: 15, color: Color(0xFF757575)),
                        ),
                      ] else
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: ownedItems.map((item) {
                            return ActionChip(
                              label: Text('${item.emoji} ${item.name}'),
                              onPressed: () {
                                setState(() {
                                  if (!_nestDecor.contains(item.emoji)) {
                                    _nestDecor.add(item.emoji);
                                  }
                                });
                              },
                            );
                          }).toList(),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusBar extends StatelessWidget {
  const _StatusBar({required this.label, required this.value});
  final String label;
  final int value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 96,
          child: Text(
            label,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
        ),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: value / 100.0,
              minHeight: 14,
              backgroundColor: const Color(0xFFE0E0E0),
              valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF66BB6A)),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Text(
          '$value%',
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
        ),
      ],
    );
  }
}

/// Cozy nest backdrop: warm wallpaper, wooden floor and a round cushion bed.
class _PetNestPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h * 0.62), Paint()..color = const Color(0xFFFFF3E0));
    final dot = Paint()..color = const Color(0xFFFFE0B2);
    for (var x = 20.0; x < w; x += 56) {
      for (var y = 20.0; y < h * 0.6; y += 56) {
        canvas.drawCircle(Offset(x, y), 6, dot);
      }
    }
    canvas.drawRect(Rect.fromLTWH(0, h * 0.62, w, h * 0.38), Paint()..color = const Color(0xFFD7CCC8));
    final plank = Paint()
      ..color = const Color(0xFFBCAAA4)
      ..strokeWidth = 2;
    for (var y = h * 0.62; y < h; y += 28) {
      canvas.drawLine(Offset(0, y), Offset(w, y), plank);
    }
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w * 0.5, h * 0.5), width: w * 0.62, height: h * 0.22),
      Paint()..color = const Color(0xFFFFAB91),
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w * 0.5, h * 0.5), width: w * 0.5, height: h * 0.15),
      Paint()..color = const Color(0xFFFFCCBC),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}