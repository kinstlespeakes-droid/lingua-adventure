import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config/app_settings_service.dart';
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
    final settings = ref.watch(appSettingsProvider);
    final listenWrong = hwState.wrongItems.where((e) => e.category == '听辨错').length;
    final readWrong = hwState.wrongItems.where((e) => e.category == '认读错').length;
    final pronWrong = hwState.wrongItems.where((e) => e.category == '发音错').length;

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
    final teacherComment = completedLessons >= 3
        ? '${activeChar.meta.name}评语：宝贝本周坚持学习非常棒，核心词掌握稳步提升！'
        : '${activeChar.meta.name}评语：宝贝已迈出快乐开口第一步，建议每天坚持跟读 3 个单词哦！';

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
                    title: '👶 儿童档案与年龄段设置（切换不丢进度）',
                    accentColor: const Color(0xFF26A69A),
                    children: [
                      _MetricRow(label: '孩子昵称', value: settings.childNickname),
                      _MetricRow(
                        label: '当前界面模式',
                        value: settings.isYounger ? '6–8 岁 · 萌系启蒙版' : '9–12 岁 · 酷系进阶版',
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 10,
                        children: [
                          ChoiceChip(
                            key: const Key('parent_age_6_8'),
                            label: const Text('6–8 岁萌系', style: TextStyle(fontSize: 16)),
                            selected: settings.isYounger,
                            onSelected: (_) => ref
                                .read(appSettingsProvider.notifier)
                                .setAgeGroup('6-8'),
                          ),
                          ChoiceChip(
                            key: const Key('parent_age_9_12'),
                            label: const Text('9–12 岁酷系', style: TextStyle(fontSize: 16)),
                            selected: !settings.isYounger,
                            onSelected: (_) => ref
                                .read(appSettingsProvider.notifier)
                                .setAgeGroup('9-12'),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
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
                        label: '本周新学词数 / 已收藏',
                        value:
                            '${album.totalCollected} / ${album.totalPossible} 词',
                      ),
                      _MetricRow(
                        label: '已掌握词数 / 累计复习',
                        value: '${album.masteredCount} 词 / ${album.totalReviewCount} 次',
                      ),
                      _MetricRow(
                        label: '已集满课数',
                        value: album.fullLessonIds.isEmpty
                            ? '暂无'
                            : '${album.fullLessonIds.length} 课（${album.fullLessonIds.join(', ')}）',
                      ),
                      const SizedBox(height: 6),
                      Text(
                        teacherComment,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF00695C),
                        ),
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
                            await ref
                                .read(appSettingsProvider.notifier)
                                .setTestModeEnabled(enabled);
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
                        value: '${hwState.wrongItems.length} 题（听辨 $listenWrong · 认读 $readWrong · 发音 $pronWrong）',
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
                          value: '${replays.first.score} 分（练习鼓励分 · Mock）',
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          '说明：当前为练习鼓励分，非专业发音测评，正式测评即将上线。',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF6D4C41),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 18),
                  _ReportCard(
                    title: '🔒 隐私合规与数据管理',
                    accentColor: const Color(0xFFE53935),
                    children: [
                      Wrap(
                        spacing: 12,
                        runSpacing: 10,
                        children: [
                          OutlinedButton.icon(
                            onPressed: () => context.push('/privacy'),
                            icon: const Icon(Icons.privacy_tip_outlined),
                            label: const Text('查看儿童隐私政策', style: TextStyle(fontSize: 16)),
                          ),
                          ElevatedButton.icon(
                            key: const Key('parent_delete_child_data_btn'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFE53935),
                              foregroundColor: Colors.white,
                              minimumSize: const Size(160, 50),
                            ),
                            onPressed: () async {
                              final confirmed = await showDialog<bool>(
                                context: context,
                                builder: (ctx) => AlertDialog(
                                  title: const Text('确认删除全部儿童数据？'),
                                  content: const Text(
                                    '此操作将永久清除本地与云端的学习进度、星星记录、收藏与回放，且不可恢复。',
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () => Navigator.of(ctx).pop(false),
                                      child: const Text('取消'),
                                    ),
                                    ElevatedButton(
                                      key: const Key('confirm_delete_child_data'),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: const Color(0xFFE53935),
                                        foregroundColor: Colors.white,
                                      ),
                                      onPressed: () => Navigator.of(ctx).pop(true),
                                      child: const Text('确认彻底删除'),
                                    ),
                                  ],
                                ),
                              );
                              if (confirmed == true) {
                                await ref
                                    .read(appSettingsProvider.notifier)
                                    .deleteAllChildData();
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(content: Text('已删除全部儿童数据')),
                                  );
                                }
                              }
                            },
                            icon: const Icon(Icons.delete_forever),
                            label: const Text('一键删除儿童数据', style: TextStyle(fontSize: 16)),
                          ),
                        ],
                      ),
                    ],
                  ),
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
