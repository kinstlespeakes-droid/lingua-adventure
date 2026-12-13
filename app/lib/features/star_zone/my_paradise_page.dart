import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config/app_settings_service.dart';
import '../../core/storage/homework_storage_service.dart';
import '../../core/storage/progress_storage_service.dart';
import '../album/word_album_service.dart';

/// Secondary page "我的乐园" housing Star Zone, Word Album, Drawing, Pet, Castle,
/// plus a self-history-only comparison card for 9-12 mode.
class MyParadisePage extends ConsumerWidget {
  const MyParadisePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(appSettingsProvider);
    final album = ref.watch(wordAlbumProvider);
    final hw = ref.watch(homeworkStorageProvider).loadState();
    final progress = ref.watch(progressStorageProvider);
    final completedLessons = [
      for (var i = 1; i <= 12; i++)
        'L1_${i.toString().padLeft(2, '0')}',
    ].where((id) => progress.getProgress(id).status == 'completed').length;

    return Scaffold(
      backgroundColor: settings.isYounger
          ? const Color(0xFFFFF8E7)
          : const Color(0xFFEFF6FF),
      appBar: AppBar(
        backgroundColor: settings.isYounger
            ? const Color(0xFFFFD54F)
            : const Color(0xFF42A5F5),
        elevation: 0,
        title: const Text(
          '🎡 我的乐园',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w900,
            color: Color(0xFF2D2318),
          ),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: const Color(0xFFFFCA28), width: 2),
              ),
              child: Row(
                children: [
                  Text(
                    '⭐ 当前星星：${hw.totalStars} 颗',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFFE65100),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '📖 收藏：${album.totalCollected}/${album.totalPossible} 词',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF37474F),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Wrap(
              spacing: 16,
              runSpacing: 16,
              children: [
                _ParadiseCard(
                  key: const Key('paradise_star_zone'),
                  emoji: '⭐',
                  title: '星星专区',
                  subtitle: '兑换贴纸皮肤 · 解锁新老师',
                  color: const Color(0xFFFF9800),
                  minHeight: settings.minTouchTarget + 44,
                  onTap: () => context.push('/star-zone'),
                ),
                _ParadiseCard(
                  key: const Key('paradise_album'),
                  emoji: '📖',
                  title: '单词收藏册',
                  subtitle: '96 词图卡 · 艾宾浩斯复习',
                  color: const Color(0xFF26A69A),
                  minHeight: settings.minTouchTarget + 44,
                  onTap: () => context.push('/album'),
                ),
                _ParadiseCard(
                  key: const Key('paradise_drawing'),
                  emoji: '🎨',
                  title: '英语画画板',
                  subtitle: '描红字母 · 自由涂鸦',
                  color: const Color(0xFFEC407A),
                  minHeight: settings.minTouchTarget + 44,
                  onTap: () => context.push('/drawing'),
                ),
                _ParadiseCard(
                  key: const Key('paradise_pet'),
                  emoji: '🐶',
                  title: '英语小宠物',
                  subtitle: '读已学单词喂波比',
                  color: const Color(0xFF66BB6A),
                  minHeight: settings.minTouchTarget + 44,
                  onTap: () => context.push('/pet'),
                ),
                _ParadiseCard(
                  key: const Key('paradise_castle'),
                  emoji: '🏰',
                  title: '我的阳光小城堡',
                  subtitle: '3D 积木搭建与贴纸',
                  color: const Color(0xFF42A5F5),
                  minHeight: settings.minTouchTarget + 44,
                  onTap: () => context.push('/castle'),
                ),
              ],
            ),
            if (!settings.isYounger) ...[
              const SizedBox(height: 22),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: const Color(0xFF90CAF9), width: 2),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '📊 我的成长对比榜（仅对比自己的历史记录）',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF1565C0),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      '• 已完成课程：$completedLessons / 12 课\n'
                      '• 最近作业得分：${hw.lastScore} 分（已完成 ${hw.completedCount}/${hw.totalCount} 题）\n'
                      '• 已掌握单词：${album.masteredCount} 词 · 累计复习 ${album.totalReviewCount} 次',
                      style: const TextStyle(fontSize: 17, height: 1.6),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ParadiseCard extends StatelessWidget {
  const _ParadiseCard({
    super.key,
    required this.emoji,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.minHeight,
    required this.onTap,
  });

  final String emoji;
  final String title;
  final String subtitle;
  final Color color;
  final double minHeight;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(24),
      onTap: onTap,
      child: Container(
        width: 260,
        constraints: BoxConstraints(minHeight: minHeight),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [color, color.withValues(alpha: 0.82)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: color.withValues(alpha: 0.25),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Text(emoji, style: const TextStyle(fontSize: 38)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
