import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/storage/progress_storage_service.dart';
import '../../core/storage/star_ledger_service.dart';
import '../lesson/l1_curriculum_data.dart';
import 'scene_3d_view.dart';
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

  /// Block library entries that have a 3D model in castle_scene.glb (drop from the sky, 0.8s).
  static const Map<String, String> _blockClips = {
    '城墙': 'drop_wall',
    '阳光塔楼': 'drop_tower',
    '农场小旗': 'drop_flag',
  };

  /// Placed blocks / stickers as chips; each new chip pops in with a 0.5s scale animation.
  Widget _placedChips() {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      alignment: WrapAlignment.center,
      children: [
        for (var i = 0; i < _placedBlocks.length; i++)
          TweenAnimationBuilder<double>(
            key: ValueKey('placed_$i'),
            tween: Tween(begin: 0.0, end: 1.0),
            duration: const Duration(milliseconds: 500),
            curve: Curves.elasticOut,
            builder: (context, v, child) => Transform.scale(scale: v, child: child),
            child: Chip(
              label: Text(_placedBlocks[i], style: const TextStyle(fontSize: 18)),
              backgroundColor: const Color(0xFFFFF8E1),
            ),
          ),
      ],
    );
  }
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
      (label: '🧱 城墙', icon: '🧱', name: '城墙', needLessons: 0, color: const Color(0xFFFFCCBC)),
      (label: '🗼 阳光塔楼', icon: '🗼', name: '阳光塔楼', needLessons: 1, color: const Color(0xFFFFF9C4)),
      (label: '🚩 农场小旗', icon: '🚩', name: '农场小旗', needLessons: 2, color: const Color(0xFFFFCDD2)),
      (label: '🌉 彩虹吊桥', icon: '🌉', name: '彩虹吊桥', needLessons: 4, color: const Color(0xFFD1C4E9)),
      (label: '👑 皇家屋顶', icon: '👑', name: '皇家屋顶', needLessons: 6, color: const Color(0xFFFFE0B2)),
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
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(color: const Color(0xFF29B6F6), width: 3),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(25),
                    child: Scene3DView(
                      key: const Key('castle_scene_3d'),
                      kind: SceneKind.castle,
                      overlay: Align(
                        alignment: Alignment.bottomCenter,
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: _placedChips(),
                        ),
                      ),
                      fallback: CustomPaint(
                      painter: _SkyGrassPainter(),
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          children: [
                            const Expanded(
                              child: Center(
                                child: FittedBox(
                                  child: Text(
                                    '🏰',
                                    style: TextStyle(fontSize: 264),
                                  ),
                                ),
                              ),
                            ),
                            _placedChips(),
                          ],
                        ),
                      ),
                    ),
                    ),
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
                        spacing: 10,
                        runSpacing: 10,
                        children: blocks.map((b) {
                          final unlocked = completedLessons >= b.needLessons;
                          return InkWell(
                            key: Key('castle_block_${b.name}'),
                            borderRadius: BorderRadius.circular(18),
                            onTap: unlocked
                                ? () {
                                    setState(() => _placedBlocks.add(b.label));
                                    final clip = _blockClips[b.name];
                                    if (clip != null) {
                                      playSceneClip(SceneKind.castle, clip);
                                    }
                                  }
                                : null,
                            child: Container(
                              width: 112,
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              decoration: BoxDecoration(
                                color: unlocked ? b.color : const Color(0xFFEEEEEE),
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                  color: unlocked
                                      ? const Color(0xFF4FC3F7)
                                      : const Color(0xFFBDBDBD),
                                  width: 2,
                                ),
                              ),
                              child: Column(
                                children: [
                                  Opacity(
                                    opacity: unlocked ? 1 : 0.35,
                                    child: Text(
                                      b.icon,
                                      style: const TextStyle(fontSize: 40),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    b.name,
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                      color: unlocked
                                          ? const Color(0xFF2D2318)
                                          : const Color(0xFF9E9E9E),
                                    ),
                                  ),
                                  Text(
                                    unlocked ? '点我放置' : '🔒 学${b.needLessons}课解锁',
                                    style: const TextStyle(
                                      fontSize: 13,
                                      color: Color(0xFF757575),
                                    ),
                                  ),
                                ],
                              ),
                            ),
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
                        children: [
                          ...ownedStickers.map(
                            (s) => ActionChip(
                              label: Text('${s.emoji} ${s.name}'),
                              onPressed: () => setState(
                                () => _placedBlocks.add('${s.emoji} ${s.name}'),
                              ),
                            ),
                          ),
                          if (ownedStickers.isEmpty)
                            ...starZoneShelfItems
                                .where((i) => i.category == 'sticker')
                                .map((s) => SampleStickerChip(item: s)),
                        ],
                      ),
                      if (ownedStickers.isEmpty)
                        const Padding(
                          padding: EdgeInsets.only(top: 6),
                          child: Text(
                            '↑ 示例贴纸：去星星专区兑换后就能贴到城堡上啦！',
                            style: TextStyle(fontSize: 14, color: Color(0xFF757575)),
                          ),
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

/// Bright blue sky, clouds and green meadow behind the castle preview.
class _SkyGrassPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, h),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF81D4FA), Color(0xFFE1F5FE)],
        ).createShader(Rect.fromLTWH(0, 0, w, h)),
    );
    canvas.drawCircle(Offset(w * 0.86, h * 0.14), h * 0.08, Paint()..color = const Color(0xFFFFEE58));
    final cloud = Paint()..color = Colors.white;
    for (final c in [Offset(w * 0.18, h * 0.15), Offset(w * 0.55, h * 0.1)]) {
      canvas.drawCircle(c, 22, cloud);
      canvas.drawCircle(c + const Offset(24, -6), 28, cloud);
      canvas.drawCircle(c + const Offset(50, 2), 20, cloud);
    }
    final grass = Path()
      ..moveTo(0, h * 0.72)
      ..quadraticBezierTo(w * 0.5, h * 0.62, w, h * 0.72)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(grass, Paint()..color = const Color(0xFF81C784));
    final front = Path()
      ..moveTo(0, h * 0.84)
      ..quadraticBezierTo(w * 0.45, h * 0.76, w, h * 0.86)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(front, Paint()..color = const Color(0xFF66BB6A));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}