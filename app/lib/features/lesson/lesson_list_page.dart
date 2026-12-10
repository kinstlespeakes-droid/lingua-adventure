import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/storage/progress_storage_service.dart';
import 'lesson_models.dart';
import 'lesson_provider.dart';

/// Kid-friendly colorful All Lessons page matching HomePage style.
class LessonListPage extends ConsumerStatefulWidget {
  const LessonListPage({
    super.key,
    this.levelFilter,
  });

  final String? levelFilter;

  @override
  ConsumerState<LessonListPage> createState() => _LessonListPageState();
}

class _LessonListPageState extends ConsumerState<LessonListPage> {
  static const Color _bgCream = Color(0xFFFFF8E7);
  static const Color _topBarColor = Color(0xFFFFE082);
  static const Color _orangeMain = Color(0xFFFF7043);
  static const Color _blueMain = Color(0xFF29B6F6);
  static const Color _greenMain = Color(0xFF66BB6A);
  static const Color _amberStar = Color(0xFFFFCA28);
  static const Color _inkDark = Color(0xFF2D2318);

  static const Map<String, String> _zhTitleMap = {
    'L1_01': '第 1 课 · 你好，米洛',
    'L1_02': '第 2 课 · 米洛的清晨',
    'L1_03': '第 3 课 · 农场小动物',
    'L1_04': '第 4 课 · 身边的颜色',
    'L1_05': '第 5 课 · 和米洛数数',
    'L1_06': '第 6 课 · 快乐一家人',
    'L1_07': '第 7 课 · 香甜水果园',
    'L1_08': '第 8 课 · 我的小教室',
    'L1_09': '第 9 课 · 天气变变变',
    'L1_10': '第 10 课 · 玩具总动员',
    'L1_11': '第 11 课 · 身体动起来',
    'L1_12': '第 12 课 · 晚安小故事',
  };

  static const List<List<Color>> _cardGradients = [
    [Color(0xFFFFA726), Color(0xFFFF7043)],
    [Color(0xFF29B6F6), Color(0xFF0288D1)],
    [Color(0xFF66BB6A), Color(0xFF2E7D32)],
    [Color(0xFFAB47BC), Color(0xFF7B1FA2)],
  ];

  int _selectedTab = 0;

  @override
  Widget build(BuildContext context) {
    final levelsAsync = ref.watch(courseLevelsProvider);
    final progressStorage = ref.watch(progressStorageProvider);

    return Scaffold(
      backgroundColor: _bgCream,
      appBar: AppBar(
        backgroundColor: _topBarColor,
        foregroundColor: _inkDark,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, size: 28),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/home');
            }
          },
        ),
        title: Text(
          widget.levelFilter == 'L1' ? 'Level 1 - Starter 冒险课程' : '全部冒险课程',
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w900,
            color: _inkDark,
          ),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: _buildBody(context, levelsAsync, progressStorage),
            ),
            _buildBottomNavBar(context),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    AsyncValue<List<CourseLevel>> levelsAsync,
    ProgressStorage progressStorage,
  ) {
    if (_selectedTab != 0) {
      final titles = {
        1: '🎮 趣味英语乐园即将开放！',
        2: '⭐ 已收集 15 颗冒险星星，继续加油！',
        3: '🛡️ 请返回首页右上角「家长入口」进行家长验证。',
      };
      return Center(
        child: Container(
          padding: const EdgeInsets.all(28),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: _orangeMain, width: 3),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                titles[_selectedTab] ?? '',
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  color: _inkDark,
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _orangeMain,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
                onPressed: () => setState(() => _selectedTab = 0),
                child: const Text('返回课程列表', style: TextStyle(fontSize: 18)),
              ),
            ],
          ),
        ),
      );
    }

    return levelsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, _) => Center(
        child: Text('加载课程失败：$err', style: const TextStyle(fontSize: 18)),
      ),
      data: (levels) {
        final filteredLevels = widget.levelFilter == null
            ? levels
            : levels.where((l) => l.level == widget.levelFilter).toList();
        final lessons = <LessonSummary>[
          for (final level in filteredLevels) ...level.lessons,
        ];
        final showLockedL2 = widget.levelFilter == null ||
            levels.any((l) => l.level == 'L2' && l.lessons.isEmpty);

        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
          child: GridView.builder(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisSpacing: 14,
              crossAxisSpacing: 14,
              childAspectRatio: 1.35,
            ),
            itemCount: lessons.length + (showLockedL2 ? 1 : 0),
            itemBuilder: (context, index) {
              if (index >= lessons.length) {
                return _buildLockedLevel2Card();
              }
              final lesson = lessons[index];
              final saved = progressStorage.getProgress(lesson.id);
              return _buildLessonCard(context, lesson, saved, index);
            },
          ),
        );
      },
    );
  }

  Widget _buildLessonCard(
    BuildContext context,
    LessonSummary lesson,
    LessonProgressData saved,
    int index,
  ) {
    final colors = _cardGradients[index % _cardGradients.length];
    final zhTitle = _zhTitleMap[lesson.id] ?? '${lesson.id} · ${lesson.title}';
    final totalMins = (lesson.duration / 60).ceil().clamp(1, 99);
    final totalSteps = lesson.lessonType == 'micro_10m' ? 2 : 5;

    final isCompleted = saved.status == 'completed';
    final isInProgress =
        !isCompleted && (saved.playSeconds > 0 || saved.currentStep > 1);

    final double progressRatio;
    final String statusText;
    final String buttonText;
    if (isCompleted) {
      progressRatio = 1.0;
      statusText = '已完成';
      buttonText = '开始学习';
    } else if (isInProgress) {
      progressRatio = (saved.currentStep / totalSteps).clamp(0.15, 0.95);
      statusText = '学习中 · 已学 ${(saved.playSeconds / 60).ceil().clamp(1, totalMins)} 分钟';
      buttonText = '继续学习';
    } else {
      progressRatio = 0.0;
      statusText = '未开始';
      buttonText = '开始学习';
    }

    return Container(
      key: Key('lesson_card_${lesson.id}'),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(
            color: Color(0x18000000),
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Colorful Cartoon Cover Header
          Expanded(
            flex: 4,
            child: ClipRRect(
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(24)),
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: colors,
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: Colors.white24,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Center(
                        child: Text(
                          isCompleted ? '🏆' : '🦁',
                          style: const TextStyle(fontSize: 24),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '预计 $totalMins 分钟',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                          Container(
                            margin: const EdgeInsets.only(top: 4),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: isCompleted
                                  ? _greenMain
                                  : (isInProgress ? _amberStar : Colors.white24),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              statusText,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w900,
                                color: isInProgress ? _inkDark : Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          // Title, progress bar & Chinese CTA button
          Expanded(
            flex: 5,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    zhTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: _inkDark,
                    ),
                  ),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: progressRatio,
                      minHeight: 8,
                      backgroundColor: const Color(0xFFFFECB3),
                      valueColor: AlwaysStoppedAnimation<Color>(
                        isCompleted ? _greenMain : _blueMain,
                      ),
                    ),
                  ),
                  ElevatedButton(
                    key: Key('lesson_btn_${lesson.id}'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isInProgress ? _amberStar : _orangeMain,
                      foregroundColor: isInProgress ? _inkDark : Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                    ),
                    onPressed: () => context.push('/lessons/${lesson.id}'),
                    child: Text(
                      buttonText,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                      ),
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

  Widget _buildLockedLevel2Card() {
    return Container(
      key: const Key('lesson_list_l2_locked'),
      decoration: BoxDecoration(
        color: const Color(0xFFECEFF1),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFB0BEC5), width: 2),
      ),
      padding: const EdgeInsets.all(16),
      child: const Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.lock_rounded, size: 42, color: Color(0xFF546E7A)),
          SizedBox(height: 8),
          Text(
            'Level 2 - Explorer',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w900,
              color: Color(0xFF37474F),
            ),
          ),
          SizedBox(height: 6),
          Text(
            '即将上线 · 0/12 课',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Color(0xFF607D8B),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomNavBar(BuildContext context) {
    const items = [
      (icon: Icons.school_rounded, label: '学习'),
      (icon: Icons.sports_esports_rounded, label: '游戏'),
      (icon: Icons.face_rounded, label: '我的'),
      (icon: Icons.admin_panel_settings_rounded, label: '家长'),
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
              borderRadius: BorderRadius.circular(20),
              onTap: () {
                if (i == 0 && _selectedTab == 0) {
                  context.go('/home');
                } else {
                  setState(() => _selectedTab = i);
                }
              },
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
}
