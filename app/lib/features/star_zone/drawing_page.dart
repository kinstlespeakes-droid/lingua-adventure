import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/storage/star_ledger_service.dart';
import '../album/word_album_service.dart';
import '../character/character_provider.dart';
import 'star_zone_catalog.dart';

class _Stroke {
  _Stroke({required this.points, required this.color, required this.width});
  final List<Offset> points;
  final Color color;
  final double width;
}

class _PlacedBadge {
  const _PlacedBadge({required this.label, required this.offset});
  final String label;
  final Offset offset;
}

/// Free drawing board with color/width selector, owned stickers & album cards,
/// local save/gallery, and teacher in-class comment. Never farms stars or uploads.
class DrawingPage extends ConsumerStatefulWidget {
  const DrawingPage({super.key});

  @override
  ConsumerState<DrawingPage> createState() => _DrawingPageState();
}

class _DrawingPageState extends ConsumerState<DrawingPage> {
  final List<_Stroke> _strokes = [];
  final List<_PlacedBadge> _badges = [];
  final List<String> _savedArtTitles = [];
  Color _selectedColor = const Color(0xFFFF7043);
  double _selectedWidth = 6.0;
  String? _teacherComment;

  static const _colors = [
    Color(0xFFFF7043),
    Color(0xFF29B6F6),
    Color(0xFF66BB6A),
    Color(0xFFFFCA28),
    Color(0xFFAB47BC),
    Color(0xFF2D2318),
  ];

  void _saveArtwork() {
    final idx = _savedArtTitles.length + 1;
    setState(() {
      _savedArtTitles.add('我的第 $idx 幅作品（${_strokes.length} 笔 · ${_badges.length} 个贴纸）');
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('🎨 作品已保存到本地画廊！（仅本机保存）', style: TextStyle(fontSize: 16)),
      ),
    );
  }

  void _askTeacherComment() {
    final meta = ref.read(characterProvider).meta;
    setState(() {
      _teacherComment =
          '${meta.emoji} ${meta.name}: "${meta.greeting.split('!').first}! Great drawing of sun and colors! 真棒的画作！"';
    });
  }

  @override
  Widget build(BuildContext context) {
    final ledger = ref.watch(starLedgerProvider);
    final album = ref.watch(wordAlbumProvider);
    final ownedStickers = starZoneShelfItems
        .where((i) => i.category == 'sticker' && ledger.unlockedItems.contains(i.id))
        .toList();

    return Scaffold(
      backgroundColor: const Color(0xFFFFF8E8),
      appBar: AppBar(
        backgroundColor: const Color(0xFFFFE082),
        elevation: 0,
        title: const Text(
          '🎨 自由画画',
          style: TextStyle(
            color: Color(0xFF2D2318),
            fontSize: 22,
            fontWeight: FontWeight.w900,
          ),
        ),
        iconTheme: const IconThemeData(color: Color(0xFF2D2318)),
        actions: [
          TextButton.icon(
            onPressed: () => setState(() {
              _strokes.clear();
              _badges.clear();
              _teacherComment = null;
            }),
            icon: const Icon(Icons.delete_sweep),
            label: const Text('清空', style: TextStyle(fontSize: 17)),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: ElevatedButton.icon(
              key: const Key('drawing_save_button'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFFF7043),
                foregroundColor: Colors.white,
              ),
              onPressed: _saveArtwork,
              icon: const Icon(Icons.save),
              label: const Text('保存作品', style: TextStyle(fontSize: 17)),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              // Canvas
              Expanded(
                flex: 3,
                child: Column(
                  children: [
                    Expanded(
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: const Color(0xFFFFB74D),
                            width: 3,
                          ),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(21),
                          child: GestureDetector(
                            onPanStart: (d) {
                              setState(() {
                                _strokes.add(
                                  _Stroke(
                                    points: [d.localPosition],
                                    color: _selectedColor,
                                    width: _selectedWidth,
                                  ),
                                );
                              });
                            },
                            onPanUpdate: (d) {
                              setState(() {
                                _strokes.last.points.add(d.localPosition);
                              });
                            },
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                CustomPaint(
                                  painter: _CanvasPainter(strokes: _strokes),
                                ),
                                ..._badges.map(
                                  (b) => Positioned(
                                    left: b.offset.dx,
                                    top: b.offset.dy,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFFFF8E1),
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(
                                          color: const Color(0xFFFFB74D),
                                        ),
                                      ),
                                      child: Text(
                                        b.label,
                                        style: const TextStyle(
                                          fontSize: 22,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (_teacherComment != null) ...[
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE8F5E9),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Text(
                          _teacherComment!,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF2E7D32),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 16),
              // Controls & Stickers
              Expanded(
                flex: 2,
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: const Color(0xFFFFCC80), width: 2),
                  ),
                  child: ListView(
                    children: [
                      const Text(
                        '🎨 选颜色',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 10,
                        children: _colors.map((c) {
                          final active = c == _selectedColor;
                          return GestureDetector(
                            onTap: () => setState(() => _selectedColor = c),
                            child: Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: c,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: active ? Colors.black : Colors.white,
                                  width: active ? 3 : 1,
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        '🖌️ 画笔粗细',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        children: [4.0, 8.0, 14.0].map((w) {
                          return ChoiceChip(
                            label: Text('${w.toInt()}px'),
                            selected: _selectedWidth == w,
                            onSelected: (_) => setState(() => _selectedWidth = w),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        '✨ 贴上已购贴纸 / 单词卡',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          ...ownedStickers.map(
                            (s) => ActionChip(
                              label: Text('${s.emoji} ${s.name}'),
                              onPressed: () {
                                setState(() {
                                  _badges.add(
                                    _PlacedBadge(
                                      label: s.emoji,
                                      offset: Offset(
                                        40.0 + (_badges.length * 36) % 240,
                                        40.0 + (_badges.length * 28) % 180,
                                      ),
                                    ),
                                  );
                                });
                              },
                            ),
                          ),
                          ...album.collectedWords.take(6).map((key) {
                            final word = key.split(':').last;
                            return ActionChip(
                              label: Text('📖 $word'),
                              onPressed: () {
                                setState(() {
                                  _badges.add(
                                    _PlacedBadge(
                                      label: word,
                                      offset: Offset(
                                        50.0 + (_badges.length * 42) % 220,
                                        60.0 + (_badges.length * 34) % 180,
                                      ),
                                    ),
                                  );
                                });
                              },
                            );
                          }),
                        ],
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton.icon(
                        onPressed: _askTeacherComment,
                        icon: const Icon(Icons.chat_bubble_outline),
                        label: const Text(
                          '请老师点评一句',
                          style: TextStyle(fontSize: 17),
                        ),
                      ),
                      if (_savedArtTitles.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        const Text(
                          '🖼️ 本地作品集',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        ..._savedArtTitles.map(
                          (t) => Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text('• $t', style: const TextStyle(fontSize: 15)),
                          ),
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
    );
  }
}

class _CanvasPainter extends CustomPainter {
  const _CanvasPainter({required this.strokes});
  final List<_Stroke> strokes;

  @override
  void paint(Canvas canvas, Size size) {
    for (final s in strokes) {
      final p = Paint()
        ..color = s.color
        ..strokeWidth = s.width
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;
      for (var i = 0; i < s.points.length - 1; i++) {
        canvas.drawLine(s.points[i], s.points[i + 1], p);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _CanvasPainter old) => true;
}
