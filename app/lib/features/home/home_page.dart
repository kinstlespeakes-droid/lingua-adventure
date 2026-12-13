import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/storage/homework_storage_service.dart';
import '../../core/storage/progress_storage_service.dart';
import '../auth/auth_provider.dart';
import '../character/character_3d_view.dart';
import '../character/character_avatar.dart';
import '../character/character_provider.dart';
import '../game/word_match_game_page.dart';
import '../lesson/lesson_models.dart';
import '../lesson/lesson_provider.dart';
import '../quests/daily_quests_service.dart';

/// Kid-friendly (ages 6-12) high-saturation cartoon landscape tablet home page.
class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  int _selectedTab = 0;

  // Warm candy-palette constants
  static const Color _topBarColor = Color(0xFFFFE082);
  static const Color _orangeMain = Color(0xFFFF7043);
  static const Color _orangeDeep = Color(0xFFE64A19);
  static const Color _blueMain = Color(0xFF29B6F6);
  static const Color _blueDeep = Color(0xFF0288D1);
  static const Color _purpleMain = Color(0xFFAB47BC);
  static const Color _amberStar = Color(0xFFFFCA28);
  static const Color _inkDark = Color(0xFF2D2318);

  @override
  Widget build(BuildContext context) {
    final levelsAsync = ref.watch(courseLevelsProvider);
    final progressStorage = ref.watch(progressStorageProvider);

    return Scaffold(
      backgroundColor: const Color(0xFFE1F5FE),
      body: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(painter: _SkyMeadowBackgroundPainter()),
          ),
          SafeArea(
            child: Column(
              children: [
                _buildTopBar(context),
                Expanded(
                  child: _buildTabBody(context, levelsAsync, progressStorage),
                ),
                _buildBottomNavBar(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopBar(BuildContext context) {
    final charState = ref.watch(characterProvider);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      decoration: const BoxDecoration(
        color: _topBarColor,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
        boxShadow: [
          BoxShadow(
            color: Color(0x1A000000),
            blurRadius: 8,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          // Tappable Milo & Luna Dual Avatars -> Free Dialogue Page
          InkWell(
            key: const Key('home_avatar_dialogue_entry'),
            borderRadius: BorderRadius.circular(32),
            onTap: () => context.push('/dialogue?lesson_id=L1_02'),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    // Sprint 5: the current teacher is the single 3D model on the home first screen.
                    Character3DView(
                      key: const Key('home_teacher_3d'),
                      character: charState.selected,
                      mood: charState.mood,
                      size: 64,
                    ),
                    const Positioned(
                      right: -4,
                      top: -4,
                      child: Text('👋', style: TextStyle(fontSize: 16)),
                    ),
                  ],
                ),
                const SizedBox(width: 6),
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    // Partner stays 2D so only one 3D model loads on the first screen.
                    CharacterAvatar(
                      character: charState.selected == CharacterId.luna
                          ? CharacterId.milo
                          : CharacterId.luna,
                      mood: CharacterMood.happy,
                      size: 54,
                    ),
                    Positioned(
                      right: -6,
                      bottom: -4,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: _blueMain,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.white, width: 1.5),
                        ),
                        child: const Text(
                          '💬',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Hi，小朋友，今天继续去农场吧！',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    color: _inkDark,
                    height: 1.15,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '点头像和 ${charState.displayName} 聊聊英语吧！',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF6D4C41),
                  ),
                ),
              ],
            ),
          ),
          const CharacterToggleSwitch(),
          const SizedBox(width: 12),
          // Star count capsule
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: _amberStar,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: Colors.white, width: 2.5),
            ),
            child: Text(
              '⭐ ${ref.watch(homeworkStateProvider).totalStars}',
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w900,
                color: _inkDark,
              ),
            ),
          ),
          const SizedBox(width: 12),
          // Parent Gate button (replaces plain logout, hides phone number)
          ElevatedButton.icon(
            key: const Key('parent_gate_button'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: _inkDark,
              elevation: 2,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
                side: const BorderSide(color: _orangeMain, width: 2),
              ),
            ),
            onPressed: () => _showParentGateDialog(context),
            icon: const Icon(Icons.shield_outlined, size: 22),
            label: const Text(
              '家长入口',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabBody(
    BuildContext context,
    AsyncValue<List<CourseLevel>> levelsAsync,
    ProgressStorage progressStorage,
  ) {
    if (_selectedTab == 1) {
      return WordMatchGamePanel(
        onBackToLearn: () => setState(() => _selectedTab = 0),
      );
    }
    if (_selectedTab == 2) {
      final totalStars = ref.watch(homeworkStateProvider).totalStars;
      return _buildSimpleTabPanel(
        emoji: '🌟',
        title: '我的星星成就',
        subtitle: '当前已收集 ⭐ $totalStars 颗冒险星星，继续上课赢取更多奖励吧！',
        accent: _purpleMain,
        secondaryAction: ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            backgroundColor: _blueMain,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
            ),
          ),
          onPressed: () => context.push('/replays'),
          icon: const Icon(Icons.mic),
          label: const Text(
            '🎙️ 我的跟读回放',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
        ),
      );
    }
    if (_selectedTab == 3) {
      return _buildParentTabPanel(context);
    }

    return levelsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, __) => Center(
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                '网络正在连接中，点击重试加载课程哦~',
                style: TextStyle(fontSize: 18, color: _inkDark),
              ),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: () => ref.invalidate(courseLevelsProvider),
                child: const Text('重试加载', style: TextStyle(fontSize: 18)),
              ),
            ],
          ),
        ),
      ),
      data: (levels) => _buildLearningDashboard(context, levels, progressStorage),
    );
  }

  Widget _buildLearningDashboard(
    BuildContext context,
    List<CourseLevel> levels,
    ProgressStorage progressStorage,
  ) {
    final allLessons = <LessonSummary>[
      for (final lvl in levels) ...lvl.lessons,
    ];
    final resumeTarget = _resolveContinueTarget(allLessons, progressStorage);
    final l1Level = levels.cast<CourseLevel?>().firstWhere(
          (l) => l?.level == 'L1',
          orElse: () => null,
        );
    final l2Level = levels.cast<CourseLevel?>().firstWhere(
          (l) => l?.level == 'L2',
          orElse: () => null,
        );

    final l1Lessons = l1Level?.lessons ?? const <LessonSummary>[];
    var l1Completed = 0;
    for (final item in l1Lessons) {
      if (progressStorage.getProgress(item.id).status == 'completed') {
        l1Completed++;
      }
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final compactHeight = constraints.maxHeight < 460;
        final content = Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildContinueBanner(context, resumeTarget),
              const SizedBox(height: 14),
              if (compactHeight)
                _buildLevelsAndActionsRow(
                  context,
                  l1Completed: l1Completed,
                  l2Count: l2Level?.lessons.length ?? 0,
                )
              else
                Expanded(
                  child: _buildLevelsAndActionsRow(
                    context,
                    l1Completed: l1Completed,
                    l2Count: l2Level?.lessons.length ?? 0,
                  ),
                ),
            ],
          ),
        );

        if (compactHeight) {
          return SingleChildScrollView(child: content);
        }
        return content;
      },
    );
  }

  Widget _buildLevelsAndActionsRow(
    BuildContext context, {
    required int l1Completed,
    required int l2Count,
  }) {
    final hwState = ref.watch(homeworkStateProvider);
    final hwSubtitle = hwState.isAllCompleted ? '已完成 3/3' : '今日 3 个任务';
    final totalStars = hwState.totalStars;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Course Levels Dual Cards (Left 62%)
        Expanded(
          flex: 5,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _buildLevel1Card(context, l1Completed),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: _buildLevel2LockedCard(l2Count),
              ),
            ],
          ),
        ),
        const SizedBox(width: 16),
        // Quick Actions 3 Colorful Big Icon Cards (Right 38%)
        Expanded(
          flex: 3,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _buildQuickActionCard(
                  key: const Key('quick_homework'),
                  icon: Icons.edit_note_rounded,
                  emoji: '✏️📓',
                  title: '我的作业',
                  subtitle: hwSubtitle,
                  gradientColors: const [Color(0xFF42A5F5), _blueDeep],
                  onTap: () => context.push('/homework'),
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: _buildQuickActionCard(
                  key: const Key('quick_stars'),
                  icon: Icons.star_rounded,
                  emoji: '⭐🏆',
                  title: '我的星星',
                  subtitle: '已获得 $totalStars 颗 · 去专区',
                  gradientColors: const [Color(0xFFFFB300), Color(0xFFFB8C00)],
                  onTap: () => context.push('/star-zone'),
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: _buildQuickActionCard(
                  key: const Key('quick_all_lessons'),
                  icon: Icons.menu_book_rounded,
                  emoji: '📖🌈',
                  title: '浏览全部课程',
                  subtitle: '今日任务 ${ref.watch(dailyQuestsProvider).completedCount}/3 · 点看课表',
                  gradientColors: const [Color(0xFF66BB6A), Color(0xFF2E7D32)],
                  onTap: () => context.push('/lessons'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  _ContinueTarget _resolveContinueTarget(
    List<LessonSummary> lessons,
    ProgressStorage storage,
  ) {
    if (lessons.isEmpty) {
      return const _ContinueTarget(
        lessonId: 'L1_01',
        title: 'L1_01 · Hello Milo! Farm Animals',
        currentStep: 1,
        totalSteps: 5,
        durationText: '预计 25 分钟',
        isReview: false,
      );
    }

    LessonSummary? inProgressLesson;
    LessonProgressData? inProgressData;
    DateTime? latestInProgressTime;

    for (final lesson in lessons) {
      final p = storage.getProgress(lesson.id);
      if (p.status == 'completed') {
        continue;
      }
      if (p.playSeconds > 0 || p.currentStep > 1 || p.updatedAt.isNotEmpty) {
        final t = DateTime.tryParse(p.updatedAt);
        if (inProgressLesson == null ||
            (t != null &&
                (latestInProgressTime == null ||
                    t.isAfter(latestInProgressTime)))) {
          inProgressLesson = lesson;
          inProgressData = p;
          latestInProgressTime = t;
        }
      }
    }

    if (inProgressLesson != null && inProgressData != null) {
      return _buildTargetFromLesson(inProgressLesson, inProgressData);
    }

    // Auto-advance to the first uncompleted lesson (e.g. L1_01 completed -> L1_02).
    for (final lesson in lessons) {
      final p = storage.getProgress(lesson.id);
      if (p.status != 'completed') {
        return _buildTargetFromLesson(lesson, p);
      }
    }

    // All unlocked lessons completed -> point to the last lesson in review mode.
    final lastLesson = lessons.last;
    final lastProgress = storage.getProgress(lastLesson.id);
    return _buildTargetFromLesson(lastLesson, lastProgress, isReview: true);
  }

  _ContinueTarget _buildTargetFromLesson(
    LessonSummary lesson,
    LessonProgressData progress, {
    bool isReview = false,
  }) {
    final totalSteps = lesson.lessonType == 'micro_10m' ? 2 : 5;
    final totalSec = lesson.duration > 0 ? lesson.duration : totalSteps * 300;
    final totalMins = (totalSec / 60).ceil().clamp(1, 999);
    final currentStep = progress.currentStep.clamp(1, totalSteps);

    String durationText;
    if (isReview) {
      durationText = '复习巩固 · 共 $totalMins 分钟';
    } else if (progress.playSeconds <= 0 && currentStep <= 1) {
      durationText = '预计 $totalMins 分钟';
    } else {
      final perStepSec = totalSec ~/ totalSteps;
      final elapsedSec =
          ((currentStep - 1) * perStepSec + progress.playSeconds)
              .clamp(1, totalSec);
      final learnedMins = (elapsedSec / 60).ceil().clamp(1, totalMins);
      final remainingMins = (totalMins - learnedMins).clamp(0, totalMins);
      durationText = remainingMins > 0
          ? '已学 $learnedMins 分钟 · 剩余 $remainingMins 分钟'
          : '已学 $learnedMins 分钟';
    }

    return _ContinueTarget(
      lessonId: lesson.id,
      title: '${lesson.id} · ${lesson.title}',
      currentStep: currentStep,
      totalSteps: totalSteps,
      durationText: durationText,
      isReview: isReview,
    );
  }

  Widget _buildContinueBanner(BuildContext context, _ContinueTarget target) {
    final ratio = target.isReview
        ? 1.0
        : (target.currentStep / target.totalSteps).clamp(0.1, 1.0);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [_blueMain, _blueDeep],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(26),
        boxShadow: const [
          BoxShadow(
            color: Color(0x330288D1),
            blurRadius: 12,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color: Colors.white24,
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Center(
              child: Text('🚀', style: TextStyle(fontSize: 30)),
            ),
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  '今日继续学习',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFFE1F5FE),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  target.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: LinearProgressIndicator(
                          value: ratio,
                          minHeight: 10,
                          backgroundColor: Colors.white24,
                          valueColor:
                              const AlwaysStoppedAnimation<Color>(_amberStar),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      target.isReview
                          ? '已完课 · ${target.durationText}'
                          : '进度：第 ${target.currentStep}/${target.totalSteps} 单元 · ${target.durationText}',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 20),
          ElevatedButton(
            key: const Key('continue_learning_button'),
            style: ElevatedButton.styleFrom(
              backgroundColor: _amberStar,
              foregroundColor: _inkDark,
              elevation: 4,
              padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
            ),
            onPressed: () => context.push('/lessons/${target.lessonId}'),
            child: const Text(
              '▶ 开始学习',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLevel1Card(BuildContext context, int completedCount) {
    final progressRatio = (completedCount / 12).clamp(0.0, 1.0);
    return InkWell(
      key: const Key('level_l1_card'),
      borderRadius: BorderRadius.circular(26),
      onTap: () => context.push('/lessons?level=L1'),
      child: Container(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFFFFA726), _orangeMain],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(26),
          boxShadow: const [
            BoxShadow(
              color: Color(0x33FF7043),
              blurRadius: 12,
              offset: Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              flex: 5,
              child: ClipRRect(
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(26)),
                child: CustomPaint(
                  painter: _FarmScenePainter(completedCount: completedCount),
                  child: const Align(
                    alignment: Alignment.topLeft,
                    child: Padding(
                      padding: EdgeInsets.all(14),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.all(Radius.circular(16)),
                        ),
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 4,
                          ),
                          child: Text(
                            '🗺️ 冒险地图 · 🐥农场',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w900,
                              color: _orangeDeep,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Level 1 - Starter',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 23,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: LinearProgressIndicator(
                      value: progressRatio,
                      minHeight: 10,
                      backgroundColor: Colors.white30,
                      valueColor:
                          const AlwaysStoppedAnimation<Color>(_amberStar),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '已学 $completedCount/12 课',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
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

  Widget _buildLevel2LockedCard(int l2Count) {
    return Container(
      key: const Key('level_l2_locked_card'),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF81D4FA), Color(0xFF4FC3F7)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: const Color(0xFF29B6F6), width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            flex: 5,
            child: ClipRRect(
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(24)),
              child: CustomPaint(
                painter: _LockedExplorerPainter(),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.lock_rounded,
                          size: 38,
                          color: Color(0xFFFFB300),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0288D1),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: const Text(
                          '即将上线',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Level 2 - Explorer',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 23,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: const LinearProgressIndicator(
                    value: 0,
                    minHeight: 10,
                    backgroundColor: Colors.white54,
                    valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFFFCA28)),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '$l2Count/12 课 · 学完 Level 1 就能打开哦！',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActionCard({
    required Key key,
    required IconData icon,
    required String emoji,
    required String title,
    required String subtitle,
    required List<Color> gradientColors,
    required VoidCallback onTap,
  }) {
    return InkWell(
      key: key,
      borderRadius: BorderRadius.circular(22),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: gradientColors,
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(22),
          boxShadow: const [
            BoxShadow(
              color: Color(0x22000000),
              blurRadius: 8,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Center(
                child: Text(emoji, style: const TextStyle(fontSize: 26)),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: Colors.white70,
                    ),
                  ),
                ],
              ),
            ),
            Icon(icon, color: Colors.white, size: 28),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomNavBar() {
    const items = [
      (icon: Icons.school_rounded, label: '📚 学习'),
      (icon: Icons.sports_esports_rounded, label: '🎮 游戏'),
      (icon: Icons.face_rounded, label: '🌟 我的'),
      (icon: Icons.admin_panel_settings_rounded, label: '👨‍👩‍👧 家长'),
    ];

    return Container(
      margin: const EdgeInsets.fromLTRB(20, 0, 20, 10),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(26),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1F000000),
            blurRadius: 12,
            offset: Offset(0, -2),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          for (var i = 0; i < items.length; i++)
            InkWell(
              key: Key('bottom_nav_$i'),
              borderRadius: BorderRadius.circular(20),
              onTap: () => setState(() => _selectedTab = i),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 22, vertical: 8),
                decoration: BoxDecoration(
                  color: _selectedTab == i ? _orangeMain : Colors.transparent,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      items[i].icon,
                      size: 24,
                      color: _selectedTab == i ? Colors.white : _inkDark,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      items[i].label,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: _selectedTab == i ? Colors.white : _inkDark,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSimpleTabPanel({
    required String emoji,
    required String title,
    required String subtitle,
    required Color accent,
    Widget? secondaryAction,
  }) {
    return Center(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 540),
        padding: const EdgeInsets.all(28),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: accent, width: 3),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(emoji, style: const TextStyle(fontSize: 52)),
            const SizedBox(height: 12),
            Text(
              title,
              style: const TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w900,
                color: _inkDark,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: Color(0xFF5D4037),
              ),
            ),
            const SizedBox(height: 20),
            if (secondaryAction != null) ...[
              secondaryAction,
              const SizedBox(height: 12),
            ],
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: accent,
                foregroundColor: Colors.white,
                padding:
                    const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(22),
                ),
              ),
              onPressed: () => setState(() => _selectedTab = 0),
              child: const Text(
                '返回学习主页',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildParentTabPanel(BuildContext context) {
    return Center(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 540),
        padding: const EdgeInsets.all(28),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: _orangeMain, width: 3),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('🛡️', style: TextStyle(fontSize: 48)),
            const SizedBox(height: 10),
            const Text(
              '家长守护中心',
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w900,
                color: _inkDark,
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              '为防止小朋友误操作，请通过算术验证后管理账号。',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 18, color: Color(0xFF5D4037)),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: _orangeMain,
                foregroundColor: Colors.white,
                padding:
                    const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(22),
                ),
              ),
              onPressed: () => _showParentGateDialog(context),
              child: const Text(
                '打开家长验证',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showParentGateDialog(BuildContext context) {
    var verified = false;
    String? errorHint;

    return showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          if (!verified) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
              title: const Text(
                '家长防误触验证',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    '请家长计算：7 + 8 = ?',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 12,
                    children: [
                      for (final ans in [13, 15, 17])
                        ElevatedButton(
                          key: Key('parent_math_$ans'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _blueMain,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 12,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                            ),
                          ),
                          onPressed: () {
                            if (ans == 15) {
                              setDialogState(() {
                                verified = true;
                                errorHint = null;
                              });
                            } else {
                              setDialogState(() {
                                errorHint = '答案不对哦，请再算一次~';
                              });
                            }
                          },
                          child: Text(
                            '$ans',
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                    ],
                  ),
                  if (errorHint != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      errorHint!,
                      style: const TextStyle(fontSize: 18, color: Colors.red),
                    ),
                  ],
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('取消', style: TextStyle(fontSize: 18)),
                ),
              ],
            );
          }

          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
            title: const Text(
              '家长设置',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
            ),
            content: const Text(
              '孩子当前处于 L1 启蒙阶段，建议每次专注学习 15–25 分钟。',
              style: TextStyle(fontSize: 18),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('返回', style: TextStyle(fontSize: 18)),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _blueMain,
                  foregroundColor: Colors.white,
                ),
                onPressed: () {
                  Navigator.of(ctx).pop();
                  context.push('/parent-report');
                },
                child: const Text('📊 查看学习报告', style: TextStyle(fontSize: 18)),
              ),
              ElevatedButton(
                key: const Key('logout_button'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _orangeMain,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
                onPressed: () {
                  Navigator.of(ctx).pop();
                  ref.read(authProvider.notifier).logout();
                },
                child: const Text('退出登录', style: TextStyle(fontSize: 18)),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ContinueTarget {
  const _ContinueTarget({
    required this.lessonId,
    required this.title,
    required this.currentStep,
    required this.totalSteps,
    required this.durationText,
    required this.isReview,
  });

  final String lessonId;
  final String title;
  final int currentStep;
  final int totalSteps;
  final String durationText;
  final bool isReview;
}

/// Soft blue sky, fluffy clouds, and green meadow background for Home.
class _SkyMeadowBackgroundPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, h),
      Paint()..color = const Color(0xFFE1F5FE),
    );
    final cloud = Paint()..color = Colors.white70;
    canvas.drawCircle(Offset(w * 0.15, h * 0.18), 38, cloud);
    canvas.drawCircle(Offset(w * 0.19, h * 0.17), 44, cloud);
    canvas.drawCircle(Offset(w * 0.23, h * 0.19), 34, cloud);
    canvas.drawCircle(Offset(w * 0.78, h * 0.15), 40, cloud);
    canvas.drawCircle(Offset(w * 0.83, h * 0.16), 34, cloud);

    final meadow = Path()
      ..moveTo(0, h * 0.74)
      ..quadraticBezierTo(w * 0.45, h * 0.66, w, h * 0.76)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(meadow, Paint()..color = const Color(0xFFDCEDC8));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Draws sunny adventure map with winding trail and 12 lesson flags for Level 1 cover.
class _FarmScenePainter extends CustomPainter {
  const _FarmScenePainter({required this.completedCount});

  final int completedCount;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Sky backdrop
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, h),
      Paint()..color = const Color(0xFF81D4FA),
    );
    // Sun
    canvas.drawCircle(
      Offset(w * 0.86, h * 0.24),
      h * 0.16,
      Paint()..color = const Color(0xFFFFEE58),
    );
    // Green meadow
    final hill1 = Path()
      ..moveTo(0, h * 0.48)
      ..quadraticBezierTo(w * 0.4, h * 0.30, w, h * 0.46)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(hill1, Paint()..color = const Color(0xFF81C784));

    // Winding adventure path
    final path = Path()
      ..moveTo(w * 0.08, h * 0.82)
      ..cubicTo(w * 0.30, h * 0.55, w * 0.55, h * 0.90, w * 0.92, h * 0.54);
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xFFFFF8E1)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10
        ..strokeCap = StrokeCap.round,
    );

    // 12 lesson milestone flags along the winding trail
    for (var i = 0; i < 12; i++) {
      final t = i / 11.0;
      final x = w * (0.08 + 0.84 * t);
      final y = h * (0.76 - 0.18 * t + (i.isEven ? -0.06 : 0.06));
      final isDone = i < completedCount;
      canvas.drawCircle(
        Offset(x, y),
        i == 2 ? 7.5 : 5.5,
        Paint()
          ..color = isDone
              ? const Color(0xFFFFCA28)
              : (i == 2 ? const Color(0xFFFF7043) : const Color(0xFF4FC3F7)),
      );
      canvas.drawCircle(
        Offset(x, y),
        i == 2 ? 7.5 : 5.5,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _FarmScenePainter old) =>
      old.completedCount != completedCount;
}

/// Draws bright sky-blue snowy mountain & colorful flag for locked Level 2 card.
class _LockedExplorerPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, h),
      Paint()..color = const Color(0xFFB3E5FC),
    );

    final mountain = Path()
      ..moveTo(0, h * 0.84)
      ..lineTo(w * 0.25, h * 0.30)
      ..lineTo(w * 0.48, h * 0.65)
      ..lineTo(w * 0.74, h * 0.22)
      ..lineTo(w, h * 0.78)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(mountain, Paint()..color = const Color(0xFF4FC3F7));

    // Snow caps
    final snowCap = Path()
      ..moveTo(w * 0.74, h * 0.22)
      ..lineTo(w * 0.64, h * 0.40)
      ..lineTo(w * 0.74, h * 0.36)
      ..lineTo(w * 0.83, h * 0.41)
      ..close();
    canvas.drawPath(snowCap, Paint()..color = Colors.white);

    // Colorful explorer flag
    canvas.drawLine(
      Offset(w * 0.74, h * 0.22),
      Offset(w * 0.74, h * 0.08),
      Paint()
        ..color = Colors.white
        ..strokeWidth = 2.4,
    );
    final flag = Path()
      ..moveTo(w * 0.74, h * 0.08)
      ..lineTo(w * 0.86, h * 0.13)
      ..lineTo(w * 0.74, h * 0.18)
      ..close();
    canvas.drawPath(flag, Paint()..color = const Color(0xFFFF7043));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
