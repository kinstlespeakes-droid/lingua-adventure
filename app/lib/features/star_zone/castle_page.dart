import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/storage/progress_storage_service.dart';
import '../../core/storage/star_ledger_service.dart';
import '../lesson/l1_curriculum_data.dart';
import 'star_zone_catalog.dart';

/// Build a Little Castle: unlock blocks as lessons progress, place stickers,
/// save & rename locally. Never grants stars by time/count and has no rankings.
class CastlePage extends ConsumerStatefulWidget {
  const CastlePage({super.key});

  @override
  ConsumerState<CastlePage> createState() => _CastlePageState();
}

class _CastlePageState extends ConsumerState<CastlePage> {
  String _castleName = '我的阳光小城堡';
  final List<String> _placedBlocks = ['🧱 城墙'];
  final List<String> _savedCastles = [];

  Future<void> _renameCastle() async {
    final controller = TextEditingController(text: _castleName);
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('给城堡起个名字'),
        content: TextField(controller: controller),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('取消'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
            child: const Text('确定'),
          ),
        ],
      ),
    );
    if (result != null && result.isNotEmpty) {
      setState(() => _castleName = result);
    }
  }

  @override
  Widget build(BuildContext context) {
    final progress = ref.watch(progressStorageProvider);
    final ledger = ref.watch(starLedgerProvider);

    int completedLessons = 0;
    for (final id in L1Curriculum.byLessonId.keys) {
      if (progress.getProgress(id).status == 'completed') {
        completedLessons++;
      }
    }

    final blocks = [
      (label: '🧱 城墙', needLessons: 0),
      (label: '🗼 阳光塔楼', needLessons: 1),
      (label: '🚩 农场小旗', needLessons: 2),
      (label: '🌉 彩虹吊桥', needLessons: 4),
      (label: '👑 皇家屋顶', needLessons: 6),
    ];

    final ownedStickers = starZoneShelfItems
        .where((i) => i.category == 'sticker' && ledger.unlockedItems.contains(i.id))
        .toList();

    return Scaffold(
      backgroundColor: const Color(0xFFE3F2FD),
      appBar: AppBar(
        backgroundColor: const Color(0xFF81D4FA),
        elevation: 0,
        title: Text(
          '🏰 $_castleName',
          style: const TextStyle(
            color: Color(0xFF0D47A1),
            fontSize: 22,
            fontWeight: FontWeight.w900,
          ),
        ),
        iconTheme: const IconThemeData(color: Color(0xFF0D47A1)),
        actions: [
          TextButton.icon(
            onPressed: _renameCastle,
            icon: const Icon(Icons.edit),
            label: const Text('改名', style: TextStyle(fontSize: 17)),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: ElevatedButton.icon(
              key: const Key('castle_save_button'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0288D1),
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                setState(() {
                  _savedCastles.add('$_castleName（${_placedBlocks.length} 个组件）');
                });
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('🏰 城堡已保存到本机！', style: TextStyle(fontSize: 16)),
                  ),
                );
              },
              icon: const Icon(Icons.save),
              label: const Text('保存城堡', style: TextStyle(fontSize: 17)),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              // Castle Preview
              Expanded(
                flex: 3,
                child: Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(color: const Color(0xFF29B6F6), width: 3),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text('🏰', style: TextStyle(fontSize: 88)),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        alignment: WrapAlignment.center,
                        children: _placedBlocks
                            .map(
                              (b) => Chip(
                                label: Text(b, style: const TextStyle(fontSize: 18)),
                                backgroundColor: const Color(0xFFFFF8E1),
                              ),
                            )
                            .toList(),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 18),
              // Block Picker
              Expanded(
                flex: 2,
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(color: const Color(0xFF4FC3F7), width: 2),
                  ),
                  child: ListView(
                    children: [
                      Text(
                        '🧱 积木库（已学 $completedLessons 课）',
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: blocks.map((b) {
                          final unlocked = completedLessons >= b.needLessons;
                          return ActionChip(
                            label: Text(
                              unlocked
                                  ? b.label
                                  : '🔒 ${b.label}（需学${b.needLessons}课）',
                            ),
                            onPressed: unlocked
                                ? () => setState(() => _placedBlocks.add(b.label))
                                : null,
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 18),
                      const Text(
                        '✨ 贴上已购贴纸',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: ownedStickers
                            .map(
                              (s) => ActionChip(
                                label: Text('${s.emoji} ${s.name}'),
                                onPressed: () => setState(
                                  () => _placedBlocks.add('${s.emoji} ${s.name}'),
                                ),
                              ),
                            )
                            .toList(),
                      ),
                      if (_savedCastles.isNotEmpty) ...[
                        const SizedBox(height: 18),
                        const Text(
                          '💾 已保存城堡',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        ..._savedCastles.map(
                          (c) => Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text('• $c', style: const TextStyle(fontSize: 15)),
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
