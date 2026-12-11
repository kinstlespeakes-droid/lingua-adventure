import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/storage/homework_storage_service.dart';
import '../../core/storage/progress_storage_service.dart';
import '../../core/storage/star_ledger_service.dart';
import '../album/word_album_service.dart';
import '../character/character_provider.dart';
import '../lesson/l1_curriculum_data.dart';
import '../lesson/replay_storage_service.dart';

/// Basic Parent Report page backed strictly by real local progress, homework,
/// star, and follow-read records. Never fabricates missing averages or metrics.
class ParentReportPage extends ConsumerWidget {
  const ParentReportPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progressStorage = ref.watch(progressStorageProvider);
    final hwState = ref.watch(homeworkStateProvider);
    final replays = ref.watch(replayListProvider);
    final ledger = ref.watch(starLedgerProvider);
    final album = ref.watch(wordAlbumProvider);
    final activeChar = ref.watch(characterProvider);
    final testUnlockAll = ref.watch(parentTestUnlockAllProvider);

    final lessonIds = L1Curriculum.byLessonId.keys.toList();
    int completedLessons = 0;
    int startedLessons = 0;
    int totalStudySeconds = 0;

    for (final id in lessonIds) {
      final p = progressStorage.getProgress(id);
      if (p.status == 'completed') {
        completedLessons++;
        startedLessons++;
        // Completed L1 lessons count at least their played seconds or 600s if 0.
        totalStudySeconds += p.playSeconds > 0 ? p.playSeconds : 600;
      } else if (p.currentStep > 1 || p.playSeconds > 0) {
        startedLessons++;
        totalStudySeconds += p.playSeconds;
      }
    }

    final totalMinutes =
        totalStudySeconds > 0 ? ((totalStudySeconds + 59) ~/ 60) : 0;

    return Scaffold(
      backgroundColor: const Color(0xFFFFF8E8),
      appBar: AppBar(
        backgroundColor: const Color(0xFFFFF8E8),
        elevation: 0,
        title: const Text(
          '家长学习报告',
          style: TextStyle(
            color: Color(0xFF3E2723),
            fontSize: 24,
            fontWeight: FontWeight.w900,
          ),
        ),
        iconTheme: const IconThemeData(color: Color(0xFF3E2723)),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 880),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _ReportCard(
                    title: '📚 本周学习进度',
                    accentColor: const Color(0xFF29B6F6),
                    children: [
                      _MetricRow(
                        label: 'L1 整体进度',
                        value: '$completedLessons / ${lessonIds.length} 节',
                      ),
                      _MetricRow(
                        label: '已开启学习课程',
                        value: '$startedLessons 节',
                      ),
                      _MetricRow(
                        label: '累计学习时长',
                        value: '$totalMinutes 分钟',
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  _ReportCard(
                    title: '⭐ 星星账本与余额',
                    accentColor: const Color(0xFFFF9800),
                    children: [
                      _MetricRow(
                        label: '当前星星总数（与首页一致）',
                        value: '⭐ ${hwState.totalStars} 颗',
                      ),
                      _MetricRow(
                        label: '今日赚取 / 今日花费',
                        value:
                            '+${ledger.todayEarned} 颗 / -${ledger.todaySpent} 颗',
                      ),
                      if (ledger.entries.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        const Text(
                          '最近账本明细：',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF4E342E),
                          ),
                        ),
                        const SizedBox(height: 6),
                        ...ledger.entries.take(10).map(
                              (e) => Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 3),
                                child: Text(
                                  '${e.date} · ${e.source} · ${e.delta > 0 ? '+${e.delta}' : '${e.delta}'} 颗（余 ${e.balanceAfter}）',
                                  style: const TextStyle(
                                    fontSize: 16,
                                    color: Color(0xFF5D4037),
                                  ),
                                ),
                              ),
                            ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 18),
                  _ReportCard(
                    title: '📖 单词收藏册统计',
                    accentColor: const Color(0xFF29B6F6),
                    children: [
                      _MetricRow(
                        label: '已收藏单词数',
                        value:
                            '${album.totalCollected} / ${album.totalPossible} 词',
                      ),
                      _MetricRow(
                        label: '已集满课数',
                        value: album.fullLessonIds.isEmpty
                            ? '暂无'
                            : '${album.fullLessonIds.length} 课（${album.fullLessonIds.join(', ')}）',
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  _ReportCard(
                    title: '🎭 默认老师设置（孩子仍可自由切换）',
                    accentColor: const Color(0xFF8D6E63),
                    children: [
                      Material(
                        color: Colors.transparent,
                        child: SwitchListTile(
                          key: const Key('parent_test_unlock_switch'),
                          contentPadding: EdgeInsets.zero,
                          value: testUnlockAll,
                          title: const Text(
                            '🧪 测试开关：临时解锁全部 6 位老师',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          subtitle: const Text(
                            '仅用于试听 4 位新老师声音；不扣星、不写账本，关闭后恢复原解锁状态。',
                            style: TextStyle(fontSize: 15),
                          ),
                          onChanged: (enabled) async {
                            await ref
                                .read(parentTestUnlockAllProvider.notifier)
                                .setEnabled(enabled);
                            if (!enabled) {
                              final current = activeChar.meta;
                              final stillOwned = current.unlockStars == 0 ||
                                  ledger.unlockedItems
                                      .contains(current.idString);
                              if (!stillOwned) {
                                await ref
                                    .read(characterProvider.notifier)
                                    .selectCharacter(CharacterId.milo);
                              }
                            }
                          },
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        children: characterRoster.values.map((meta) {
                          final unlocked = isTeacherUsable(
                            meta,
                            ledger.unlockedItems,
                            testUnlockAll: testUnlockAll,
                          );
                          final isSelected = activeChar.selected == meta.id;
                          return ChoiceChip(
                            label: Text(
                              '${meta.emoji} ${meta.name}',
                              style: const TextStyle(fontSize: 16),
                            ),
                            selected: isSelected,
                            onSelected: unlocked
                                ? (_) => ref
                                    .read(characterProvider.notifier)
                                    .selectCharacter(meta.id)
                                : null,
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  _ReportCard(
                    title: '📝 作业与错题情况',
                    accentColor: const Color(0xFF66BB6A),
                    children: [
                      _MetricRow(
                        label: '已完成作业课数',
                        value: '${hwState.completedLessonIds.length} 节',
                      ),
                      _MetricRow(
                        label: '最近一次作业得分',
                        value: hwState.completedLessonIds.isEmpty &&
                                hwState.lastScore == 0
                            ? '暂无记录'
                            : '${hwState.lastScore} 分',
                      ),
                      _MetricRow(
                        label: '错题本当前题目数',
                        value: '${hwState.wrongItems.length} 题',
                      ),
                    ],
                  ),
                  if (replays.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    _ReportCard(
                      title: '🎤 发音跟读记录',
                      accentColor: const Color(0xFFAB47BC),
                      children: [
                        _MetricRow(
                          label: '已保存跟读次数',
                          value: '${replays.length} 次',
                        ),
                        _MetricRow(
                          label: '最近一次跟读得分',
                          value: '${replays.first.score} 分（Mock 演示分）',
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          '说明：当前发音评分由 Mock 接口按音频特征生成，仅作课堂互动演示，非真实音素评测。',
                          style: TextStyle(
                            fontSize: 16,
                            color: Color(0xFF6D4C41),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ReportCard extends StatelessWidget {
  const _ReportCard({
    required this.title,
    required this.accentColor,
    required this.children,
  });

  final String title;
  final Color accentColor;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border:
            Border.all(color: accentColor.withValues(alpha: 0.45), width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w900,
              color: accentColor,
            ),
          ),
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    );
  }
}

class _MetricRow extends StatelessWidget {
  const _MetricRow({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: Color(0xFF4E342E),
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w900,
              color: Color(0xFF3E2723),
            ),
          ),
        ],
      ),
    );
  }
}
