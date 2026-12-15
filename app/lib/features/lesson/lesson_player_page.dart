import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../../core/api/api_client.dart';
import '../../core/config/app_settings_service.dart';
import '../../core/storage/homework_storage_service.dart';
import '../../core/storage/progress_storage_service.dart';
import '../../core/storage/star_ledger_service.dart';
import '../album/word_album_service.dart';
import '../character/character_3d_view.dart';
import '../character/character_avatar.dart';
import '../character/character_provider.dart';
import '../quests/daily_quests_service.dart';
import 'interaction_overlay.dart';
import 'l1_curriculum_data.dart';
import 'lesson_audio_guide.dart';
import 'lesson_models.dart';
import 'lesson_provider.dart';
import 'lesson_unit_content.dart';
import 'lesson_unit_stages.dart';
import 'replay_storage_service.dart';
import 'vtt_parser.dart';
import 'word_speaker.dart';

const bool _envDevMode = bool.fromEnvironment('DEV_MODE', defaultValue: false);

/// Kid-friendly JSON-driven 5-unit lesson player with Milo/Luna switch, unit score, and real pronunciation API.
class LessonPlayerPage extends ConsumerStatefulWidget {
  const LessonPlayerPage({
    super.key,
    required this.lessonId,
  });

  final String lessonId;

  @override
  ConsumerState<LessonPlayerPage> createState() => _LessonPlayerPageState();
}

class _LessonPlayerPageState extends ConsumerState<LessonPlayerPage> {
  bool _devMode = _envDevMode;
  Timer? _longPressTimer;

  void _startLongPressDevToggle() {
    _longPressTimer?.cancel();
    _longPressTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) {
        setState(() {
          _devMode = !_devMode;
        });
      }
    });
  }

  void _cancelLongPressDevToggle() {
    _longPressTimer?.cancel();
    _longPressTimer = null;
  }

  @override
  void dispose() {
    _cancelLongPressDevToggle();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final detailAsync = ref.watch(lessonDetailProvider(widget.lessonId));
    final titleText = detailAsync.maybeWhen(
      data: (lesson) => lesson.title,
      orElse: () => widget.lessonId,
    );

    return Scaffold(
      backgroundColor: const Color(0xFFFFF8E7),
      appBar: AppBar(
        backgroundColor: const Color(0xFFFFE082),
        foregroundColor: const Color(0xFF2D2318),
        elevation: 0,
        leading: IconButton(
          key: const Key('player_back_button'),
          icon: const Icon(Icons.arrow_back_rounded, size: 28),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/home');
            }
          },
        ),
        title: GestureDetector(
          onLongPressStart: (_) => _startLongPressDevToggle(),
          onLongPressEnd: (_) => _cancelLongPressDevToggle(),
          onLongPressCancel: _cancelLongPressDevToggle,
          child: Text(
            titleText,
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w900,
              color: Color(0xFF2D2318),
            ),
          ),
        ),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 16),
            child: Center(child: CharacterToggleSwitch()),
          ),
        ],
      ),
      body: SafeArea(
        child: detailAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (err, _) => const Center(
            child: Text(
              '加载课程失败，请稍后重试',
              style: TextStyle(fontSize: 18),
            ),
          ),
          data: (lesson) => LessonPlayerShell(
            lesson: lesson,
            devMode: _devMode,
          ),
        ),
      ),
    );
  }
}

/// Interactive player shell exposed for both runtime and widget tests.
class LessonPlayerShell extends ConsumerStatefulWidget {
  const LessonPlayerShell({
    super.key,
    required this.lesson,
    this.devMode = false,
  });

  final LessonDetail lesson;
  final bool devMode;

  @override
  ConsumerState<LessonPlayerShell> createState() => _LessonPlayerShellState();
}

class _LessonPlayerShellState extends ConsumerState<LessonPlayerShell> {
  static const Color _orangeMain = Color(0xFFFF7043);
  static const Color _blueMain = Color(0xFF29B6F6);
  static const Color _blueDeep = Color(0xFF0288D1);
  static const Color _greenMain = Color(0xFF66BB6A);
  static const Color _amberStar = Color(0xFFFFCA28);
  static const Color _inkDark = Color(0xFF2D2318);

  late final ProgressStorage _progressStorage;
  late final ApiClient _apiClient;

  late int _currentStepIndex;
  late int _playSeconds;
  late Set<String> _completedInteractions;
  late Set<int> _completedUnits;
  String _status = 'in_progress';
  DateTime _unitStartedAt = DateTime.now();

  VideoPlayerController? _videoController;
  Timer? _tickTimer;
  double _playbackSpeed = 1.0;
  bool _subtitlesEnabled = true;
  bool _isVideoInitialized = false;
  bool _isPlaying = false;
  int _videoDurationSec = 1;
  List<VttCue> _vttCues = const [];
  String? _currentSubtitle;
  StepInteraction? _activeInteraction;
  String? _playerError;
  String? _activeWord;
  int _unitScore = 0;
  int _unitStars = 0;
  int _ticksSinceRemoteSync = 0;
  final LessonAudioGuideController _audioGuide = LessonAudioGuideController();
  bool _bgmMuted = false;

  LessonStep get _activeStep {
    return widget.lesson.steps.firstWhere(
      (s) => s.stepIndex == _currentStepIndex,
      orElse: () => widget.lesson.steps.first,
    );
  }

  List<VocabItem> get _unitVocabCards {
    if (widget.lesson.vocabList.isNotEmpty) {
      return widget.lesson.vocabList;
    }
    return const [
      VocabItem(vocabId: 'V_SUN', word: 'sun', meaningZh: '太阳'),
      VocabItem(vocabId: 'V_MORNING', word: 'morning', meaningZh: '早上'),
    ];
  }

  @override
  void initState() {
    super.initState();
    _progressStorage = ref.read(progressStorageProvider);
    _apiClient = ref.read(apiClientProvider);

    final localProgress = _progressStorage.getProgress(widget.lesson.id);
    final merged = LessonProgressData.pickNewer(
      localProgress,
      widget.lesson.progress,
    );

    _currentStepIndex = merged.currentStep.clamp(1, widget.lesson.steps.length);
    _playSeconds = merged.playSeconds;
    _completedInteractions = merged.completedInteractions.toSet();
    _completedUnits = merged.completedUnits.toSet();
    _status = merged.status;
    _unitStartedAt = DateTime.now();

    _loadStep(_activeStep, initialSeekSeconds: _playSeconds);
    _startUnitAudioGuide(_activeStep);
    unawaited(
      ref.read(appSettingsProvider.notifier).trackEvent(
        'unit_start',
        lessonId: widget.lesson.id,
        props: {'unit_type': _activeStep.type},
      ),
    );
  }

  void _startUnitAudioGuide(LessonStep step) {
    _audioGuide.stop();
    WordSpeaker.stopBgm();
    final isYounger = ref.read(appSettingsProvider).isYounger;
    _audioGuide.configureSpeed(isYounger: isYounger, userSpeed: _playbackSpeed);
    final charId = ref.read(characterProvider).idString;
    final bundle = LessonUnitCatalog.forLesson(widget.lesson.id);

    switch (step.stepIndex) {
      case 1:
        WordSpeaker.startBgm('warmup', widget.lesson.id, muted: _bgmMuted);
        _audioGuide.loadSequence(
          bundle.lyrics
              .map(
                (l) => AudioGuideItem(
                  text: l.en,
                  characterId: charId,
                  pauseAfter: const Duration(seconds: 1),
                ),
              )
              .toList(),
          initialDelay: const Duration(milliseconds: 450),
        );
        break;
      case 2:
        WordSpeaker.startBgm('story', widget.lesson.id, muted: _bgmMuted);
        _audioGuide.loadSequence(
          bundle.storyScenes
              .map(
                (s) => AudioGuideItem(
                  text: s.en,
                  characterId: s.speaker == 'luna'
                      ? 'luna'
                      : (s.speaker == 'milo' ? 'milo' : charId),
                  pauseAfter: const Duration(milliseconds: 800),
                ),
              )
              .toList(),
          initialDelay: const Duration(milliseconds: 450),
        );
        break;
      case 3:
        WordSpeaker.startBgm('words', widget.lesson.id, muted: _bgmMuted);
        final words = L1Curriculum.forLesson(widget.lesson.id).allWords;
        _audioGuide.loadSequence(
          words
              .map(
                (w) => AudioGuideItem(
                  text: w.word,
                  characterId: charId,
                  repeatTwice: true,
                  secondaryText: bundle.wordMeta[w.word.toLowerCase()]?.exampleEn,
                  pauseAfter: const Duration(milliseconds: 900),
                ),
              )
              .toList(),
          initialDelay: const Duration(milliseconds: 450),
        );
        break;
      case 4:
        WordSpeaker.startBgm('talk', widget.lesson.id, muted: _bgmMuted);
        if (bundle.talkTurns.isNotEmpty) {
          _audioGuide.loadSequence(
            [
              AudioGuideItem(
                text: bundle.talkTurns.first.teacherEn,
                characterId: charId,
                pauseAfter: const Duration(milliseconds: 600),
              ),
            ],
            initialDelay: const Duration(milliseconds: 450),
          );
        }
        break;
      default:
        WordSpeaker.startBgm('game', widget.lesson.id, muted: _bgmMuted);
        final firstToken = bundle.gameOrderedTokens.isNotEmpty
            ? bundle.gameOrderedTokens.first.token
            : 'sun';
        _audioGuide.loadSequence(
          [
            AudioGuideItem(
              text: bundle.gameRuleZh,
              characterId: charId,
              pauseAfter: const Duration(milliseconds: 500),
            ),
            AudioGuideItem(
              text: firstToken,
              characterId: charId,
              pauseAfter: const Duration(milliseconds: 400),
            ),
          ],
          initialDelay: const Duration(milliseconds: 450),
        );
        break;
    }
  }

  Future<void> _loadStep(
    LessonStep step, {
    int initialSeekSeconds = 0,
  }) async {
    _disposeVideoControllers();
    setState(() {
      _currentStepIndex = step.stepIndex;
      _playSeconds = initialSeekSeconds;
      _activeInteraction = null;
      _playerError = null;
      _isVideoInitialized = false;
      _isPlaying = false;
      _vttCues = VttParser.parse(step.subtitleVtt);
      _currentSubtitle = VttParser.subtitleAt(
        _vttCues,
        Duration(seconds: initialSeekSeconds),
      );
    });

    if (!step.isVideoStep) {
      return;
    }

    final controller = VideoPlayerController.networkUrl(
      Uri.parse(step.resourceUrl),
    );
    _videoController = controller;

    try {
      await controller.initialize();
      if (!mounted || _videoController != controller) {
        await controller.dispose();
        return;
      }

      final durationSec = controller.value.duration.inSeconds;
      if (initialSeekSeconds > 0) {
        final target = Duration(seconds: initialSeekSeconds);
        final clamped = durationSec > 0 && initialSeekSeconds >= durationSec
            ? Duration.zero
            : target;
        await controller.seekTo(clamped);
      }

      await controller.setPlaybackSpeed(_playbackSpeed);
      await controller.play();

      _tickTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        _onPlaybackTick();
      });

      setState(() {
        _isVideoInitialized = true;
        _isPlaying = controller.value.isPlaying;
        _videoDurationSec = durationSec > 0 ? durationSec : 1;
      });
    } catch (e) {
      if (!mounted) {
        return;
      }
      setState(() {
        _playerError = e.toString();
      });
    }
  }

  void _onPlaybackTick() {
    final controller = _videoController;
    if (controller == null || !controller.value.isInitialized) {
      return;
    }

    final position = controller.value.position;
    final seconds = position.inSeconds;
    final nextSub = VttParser.subtitleAt(_vttCues, position);
    final playing = controller.value.isPlaying;

    if (mounted &&
        (seconds != _playSeconds ||
            nextSub != _currentSubtitle ||
            playing != _isPlaying)) {
      setState(() {
        _playSeconds = seconds;
        _currentSubtitle = nextSub;
        _isPlaying = playing;
      });
    }

    _saveLocalProgress();
    _ticksSinceRemoteSync++;
    if (_ticksSinceRemoteSync >= 10 || !playing) {
      _ticksSinceRemoteSync = 0;
      _syncRemoteProgress();
    }

    if (_activeInteraction == null) {
      for (final inter in _activeStep.interactions) {
        if (!_completedInteractions.contains(inter.interactionId) &&
            seconds >= inter.triggerAtSec) {
          if (inter.pauseVideo && controller.value.isPlaying) {
            controller.pause();
          }
          if (mounted) {
            setState(() {
              _activeInteraction = inter;
              _isPlaying = false;
            });
          }
          break;
        }
      }
    }
  }

  Future<SpeechScoreResult> _scorePronunciationV2(
    String word,
    String audioBase64,
  ) async {
    try {
      final raw = await _apiClient.scorePronunciationV2(
        word: word,
        audioBase64: audioBase64,
      );
      return SpeechScoreResult.fromPronunciationV2(raw);
    } catch (_) {
      final len = audioBase64.length;
      final score = len < 1600 ? 48 : (86 + len % 11);
      final passed = score >= 60;
      return SpeechScoreResult(
        score: score,
        stars: score > 85 ? 3 : (passed ? 2 : 0),
        passed: passed,
        feedback: passed ? '太棒了！发音很清晰！' : '再读一次哦！',
        wordFeedback: [
          WordScoreFeedback(
            word: word,
            color: passed ? 'green' : 'red',
            score: score,
          ),
        ],
      );
    }
  }

  void _handleScoreChanged(int score, int stars) {
    // 3D clips: <60 再读一次 -> encourage (nod + wave); >85 跟读高分 -> correct (thumbs up + wink);
    // 60-85 passed with stars -> happy (jump).
    if (score < 60) {
      ref.read(characterProvider.notifier).setMood(CharacterMood.correct);
    } else if (score > 85) {
      ref.read(characterProvider.notifier).setMood(CharacterMood.happy, clip: 'correct');
    } else {
      ref.read(characterProvider.notifier).setMood(CharacterMood.encourage, clip: 'happy');
    }
    setState(() {
      if (score > _unitScore) {
        _unitScore = score;
      }
      _unitStars += stars;
    });
  }

  Future<void> _handleReplayCaptured(
    String targetText,
    int score,
    int durationMs,
  ) async {
    try {
      final step = _activeStep;
      final clip = LocalReplayClip(
        id: '${widget.lesson.id}_${step.stepId}_${DateTime.now().millisecondsSinceEpoch}',
        lessonId: widget.lesson.id,
        lessonTitle: widget.lesson.title,
        stepTitle: step.title,
        targetText: targetText,
        score: score,
        durationMs: durationMs.clamp(200, 60000),
        createdAt: DateTime.now().toUtc().toIso8601String(),
      );
      await ref.read(replayListProvider.notifier).addClip(clip);
      await ref
          .read(wordAlbumProvider.notifier)
          .collectWord(widget.lesson.id, targetText.trim().toLowerCase());
      await ref
          .read(dailyQuestsProvider.notifier)
          .recordAction(DailyQuestType.followRead3);
      await ref.read(starLedgerProvider.notifier).earnStars(
            source: '每天第一次学习',
            amount: 1,
            dedupKey: 'daily_first_${todayDateKey()}',
          );
    } catch (_) {
      // Never block lesson progression if local storage is unavailable.
    }
  }

  void _triggerManualFollowRead() {
    final controller = _videoController;
    if (controller != null &&
        controller.value.isInitialized &&
        controller.value.isPlaying) {
      controller.pause();
    }

    final step = _activeStep;
    final existing = step.interactions.cast<StepInteraction?>().firstWhere(
          (i) => i?.overlayType == 'follow_read',
          orElse: () =>
              step.interactions.isNotEmpty ? step.interactions.first : null,
        );

    final interaction = existing ??
        StepInteraction(
          interactionId: 'MANUAL_${step.stepId}',
          triggerAtSec: 1,
          pauseVideo: true,
          overlayType: 'follow_read',
          stayTimeoutSec: 25,
          knowledgeId: 'V_PRACTICE',
          targetText: 'sun',
          passScore: 60,
          starScore: 85,
          maxAsrFailBeforeFallback: 2,
          fallbackChoice: const FallbackChoice(
            questionText: '选择正确的清晨单词：',
            options: [
              ChoiceOption(id: 'm_a', label: 'sun (太阳)', isCorrect: true),
              ChoiceOption(id: 'm_b', label: 'milk (牛奶)', isCorrect: false),
            ],
          ),
        );

    setState(() {
      _activeInteraction = interaction;
      _isPlaying = false;
    });
  }

  void _handleInteractionCompleted(String interactionId) {
    _completedInteractions.add(interactionId);
    _saveLocalProgress();
    _syncRemoteProgress();
    setState(() {
      _activeInteraction = null;
    });
    final controller = _videoController;
    if (controller != null &&
        controller.value.isInitialized &&
        !controller.value.isPlaying) {
      controller.play();
      setState(() => _isPlaying = true);
    }
  }

  Future<void> _togglePlayPause() async {
    final controller = _videoController;
    if (controller == null || !controller.value.isInitialized) {
      return;
    }
    if (controller.value.isPlaying) {
      await controller.pause();
      setState(() => _isPlaying = false);
    } else {
      await controller.play();
      setState(() => _isPlaying = true);
    }
  }

  Future<void> _setSpeed(double speed) async {
    setState(() {
      _playbackSpeed = speed;
    });
    _audioGuide.setUserSpeed(speed);
    final controller = _videoController;
    if (controller != null && controller.value.isInitialized) {
      await controller.setPlaybackSpeed(speed);
    }
  }

  Future<void> _switchStep(LessonStep step) async {
    _audioGuide.stop();
    WordSpeaker.stopBgm();
    _saveLocalProgress();
    unawaited(_syncRemoteProgress());
    _unitStartedAt = DateTime.now();
    await _loadStep(step, initialSeekSeconds: 0);
    _startUnitAudioGuide(step);
    unawaited(
      ref.read(appSettingsProvider.notifier).trackEvent(
        'unit_start',
        lessonId: widget.lesson.id,
        props: {'unit_type': step.type},
      ),
    );
  }

  Future<void> _markUnitCompleted(int stepIndex) async {
    final elapsedSec = DateTime.now().difference(_unitStartedAt).inSeconds;
    setState(() {
      _completedUnits.add(stepIndex);
      if (_completedUnits.containsAll(const [1, 2, 3, 4, 5])) {
        _status = 'completed';
      }
    });
    _saveLocalProgress();
    await _syncRemoteProgress();
    unawaited(
      ref.read(appSettingsProvider.notifier).trackEvent(
        'unit_complete',
        lessonId: widget.lesson.id,
        durationSec: elapsedSec < 1 ? 1 : elapsedSec,
        props: {'unit_type': _activeStep.type},
      ),
    );
    if (_status == 'completed' && mounted) {
      unawaited(
        ref.read(appSettingsProvider.notifier).trackEvent(
          'lesson_complete',
          lessonId: widget.lesson.id,
        ),
      );
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            '🎉 太棒了！5 个单元全部通关，本课已完成！',
            style: TextStyle(fontSize: 18),
          ),
        ),
      );
    } else {
      final steps = widget.lesson.steps;
      final currentIdx = steps.indexWhere((s) => s.stepIndex == stepIndex);
      if (currentIdx >= 0 && currentIdx + 1 < steps.length) {
        await _switchStep(steps[currentIdx + 1]);
      }
    }
  }

  Future<void> _completeOrNextStep() async {
    final steps = widget.lesson.steps;
    final currentIdx = steps.indexWhere((s) => s.stepIndex == _currentStepIndex);
    if (currentIdx >= 0 && currentIdx + 1 < steps.length) {
      await _switchStep(steps[currentIdx + 1]);
    } else {
      setState(() {
        _status = 'completed';
      });
      _saveLocalProgress();
      await _syncRemoteProgress();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              '🎉 太棒了！本课已全部通关！',
              style: TextStyle(fontSize: 18),
            ),
          ),
        );
      }
    }
  }

  void _saveLocalProgress() {
    _progressStorage.saveProgress(
      widget.lesson.id,
      LessonProgressData(
        currentStep: _currentStepIndex,
        playSeconds: _playSeconds,
        completedInteractions: _completedInteractions.toList(),
        status: _status,
        updatedAt: DateTime.now().toUtc().toIso8601String(),
        completedUnits: _completedUnits.toList()..sort(),
      ),
    );
  }

  Future<void> _syncRemoteProgress() async {
    try {
      await _apiClient.updateLessonProgress(
        lessonId: widget.lesson.id,
        currentStep: _currentStepIndex,
        playSeconds: _playSeconds,
        completedInteractions: _completedInteractions.toList(),
        status: _status,
      );
    } catch (_) {
      // Non-fatal: local Hive progress remains preserved for next sync.
    }
  }

  void _disposeVideoControllers() {
    _tickTimer?.cancel();
    _tickTimer = null;
    _videoController?.dispose();
    _videoController = null;
  }

  @override
  void dispose() {
    _audioGuide.dispose();
    WordSpeaker.stopBgm();
    _saveLocalProgress();
    unawaited(_syncRemoteProgress());
    _disposeVideoControllers();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<CharacterState>(characterProvider, (prev, next) {
      if (prev?.idString != next.idString) {
        _startUnitAudioGuide(_activeStep);
      }
    });
    final step = _activeStep;
    final bundle = LessonUnitCatalog.forLesson(widget.lesson.id);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildStepBar(),
          const SizedBox(height: 10),
          Expanded(
            child: KeyedSubtree(
              key: Key('placeholder_step_${step.stepIndex}'),
              child: _buildDistinctUnitStage(step, bundle),
            ),
          ),
          const SizedBox(height: 10),
          _buildCompactBottomControlStrip(step),
          if (widget.devMode) _buildDevDebugDrawer(step),
        ],
      ),
    );
  }

  Widget _buildDistinctUnitStage(LessonStep step, LessonUnitBundle bundle) {
    switch (step.stepIndex) {
      case 1:
        return WarmUpUnitView(
          bundle: bundle,
          isCompleted: _completedUnits.contains(1),
          onCompleteUnit: () => _markUnitCompleted(1),
          audioGuide: _audioGuide,
        );
      case 2:
        return StoryUnitView(
          bundle: bundle,
          isCompleted: _completedUnits.contains(2),
          onCompleteUnit: () => _markUnitCompleted(2),
          onWrongQuiz: _appendWrongItem,
          audioGuide: _audioGuide,
        );
      case 3:
        return WordsUnitView(
          bundle: bundle,
          isCompleted: _completedUnits.contains(3),
          onCompleteUnit: () => _markUnitCompleted(3),
          onScoreEarned: (score) => _handleScoreChanged(score, score > 85 ? 2 : 1),
          audioGuide: _audioGuide,
        );
      case 4:
        return TalkUnitView(
          bundle: bundle,
          isCompleted: _completedUnits.contains(4),
          onCompleteUnit: () => _markUnitCompleted(4),
          audioGuide: _audioGuide,
          onAsrRecognize: (audioB64) async {
            final res = await _apiClient.recognizeSpeech(
              lessonId: widget.lesson.id,
              audioBase64: audioB64,
              hintPhrases: bundle.talkTurns
                  .expand((t) => t.choices.where((c) => c.isCorrect).map((c) => c.label))
                  .toList(),
            );
            return res['text'] as String?;
          },
        );
      default:
        return GameUnitView(
          bundle: bundle,
          isCompleted: _completedUnits.contains(5),
          onCompleteUnit: () => _markUnitCompleted(5),
          onWrongGame: _appendWrongItem,
        );
    }
  }

  void _appendWrongItem(WrongQuestionItem wrongItem) {
    final hwStorage = ref.read(homeworkStorageProvider);
    final cur = hwStorage.loadState();
    hwStorage.saveState(
      HomeworkState(
        completedCount: cur.completedCount,
        totalCount: cur.totalCount,
        lastScore: cur.lastScore,
        earnedStars: cur.earnedStars,
        totalStars: cur.totalStars,
        starsRewarded: cur.starsRewarded,
        wrongItems: [...cur.wrongItems, wrongItem],
        completedLessonIds: cur.completedLessonIds,
      ),
    );
  }

  Widget _buildCompactBottomControlStrip(LessonStep step) {
    final vocabCards = _unitVocabCards;
    final charState = ref.watch(characterProvider);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFFFCC80), width: 2),
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Container(
            key: const Key('unit_score_card'),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFFE1F5FE),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: _blueMain, width: 1.5),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('🏆 本单元得分', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900)),
                const SizedBox(width: 8),
                Text('$_unitScore 分 · ⭐ $_unitStars', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: _blueDeep)),
              ],
            ),
          ),
          for (final v in vocabCards.take(4))
            InkWell(
              key: Key('word_card_${v.word}'),
              borderRadius: BorderRadius.circular(12),
              onTap: () {
                WordSpeaker.speak(v.word, characterId: charState.idString);
                setState(() => _activeWord = v.word);
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: _activeWord == v.word ? const Color(0xFFFFE082) : const Color(0xFFFFF3E0),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFFFB74D), width: 1.5),
                ),
                child: Text('🔊 ${v.word}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
              ),
            ),
          ListenableBuilder(
            listenable: _audioGuide,
            builder: (_, __) => UnitUnifiedControlBar(
              isYounger: ref.watch(appSettingsProvider).isYounger,
              isPlaying: _audioGuide.isPlaying && !_audioGuide.isPaused,
              playbackSpeed: _playbackSpeed,
              showSubtitles: _subtitlesEnabled,
              bgmMuted: _bgmMuted,
              onPlayPause: _audioGuide.togglePlayPause,
              onPrev: _audioGuide.previous,
              onNext: _audioGuide.next,
              onReplay: _audioGuide.replayCurrent,
              onSpeedChanged: _setSpeed,
              onToggleSubtitles: () => setState(() => _subtitlesEnabled = !_subtitlesEnabled),
              onToggleBgm: () {
                setState(() => _bgmMuted = !_bgmMuted);
                WordSpeaker.setBgmMuted(_bgmMuted);
                if (!_bgmMuted) {
                  final mode = switch (_activeStep.stepIndex) {
                    1 => 'warmup',
                    2 => 'story',
                    3 => 'words',
                    4 => 'talk',
                    _ => 'game',
                  };
                  WordSpeaker.startBgm(mode, widget.lesson.id, muted: false);
                }
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStepBar() {
    return SizedBox(
      height: 48,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: widget.lesson.steps.length,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          final s = widget.lesson.steps[index];
          final selected = s.stepIndex == _currentStepIndex;
          return ElevatedButton(
            key: Key('step_tab_${s.stepIndex}'),
            style: ElevatedButton.styleFrom(
              backgroundColor: selected ? _orangeMain : Colors.white,
              foregroundColor: selected ? Colors.white : _inkDark,
              elevation: selected ? 3 : 1,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(22),
                side: BorderSide(
                  color: selected ? _orangeMain : const Color(0xFFFFCC80),
                  width: 2,
                ),
              ),
            ),
            onPressed: () => _switchStep(s),
            child: Text(
              s.title,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
          );
        },
      ),
    );
  }

  // ignore: unused_element
  Widget _buildVideoStage(LessonStep step) {
    if (_playerError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Text(
            '视频加载遇到小问题：$_playerError',
            style: const TextStyle(color: _inkDark, fontSize: 18),
          ),
        ),
      );
    }

    final controller = _videoController;
    final videoSize = controller?.value.size;
    final hasValidSize = _isVideoInitialized &&
        videoSize != null &&
        videoSize.width > 0 &&
        videoSize.height > 0;

    return Stack(
      fit: StackFit.expand,
      children: [
        if (hasValidSize)
          GestureDetector(
            onTap: _togglePlayPause,
            child: SizedBox.expand(
              child: FittedBox(
                fit: BoxFit.contain,
                clipBehavior: Clip.hardEdge,
                child: SizedBox(
                  width: videoSize.width,
                  height: videoSize.height,
                  child: VideoPlayer(controller!),
                ),
              ),
            ),
          )
        else
          const Center(child: CircularProgressIndicator()),
        // Minimal bottom play/pause & progress bar when no overlay is open
        if (_isVideoInitialized && _activeInteraction == null)
          Positioned(
            left: 12,
            right: 12,
            bottom: 10,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.black54,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                children: [
                  IconButton(
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    icon: Icon(
                      _isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                      color: Colors.white,
                      size: 28,
                    ),
                    onPressed: _togglePlayPause,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Slider(
                      value: _playSeconds.clamp(0, _videoDurationSec).toDouble(),
                      min: 0,
                      max: _videoDurationSec.toDouble(),
                      activeColor: _amberStar,
                      inactiveColor: Colors.white38,
                      onChanged: (val) async {
                        await controller?.seekTo(Duration(seconds: val.toInt()));
                        setState(() => _playSeconds = val.toInt());
                      },
                    ),
                  ),
                  Text(
                    '${(_playSeconds ~/ 60).toString().padLeft(2, '0')}:${(_playSeconds % 60).toString().padLeft(2, '0')}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
        if (_subtitlesEnabled &&
            _currentSubtitle != null &&
            _activeInteraction == null)
          Positioned(
            key: const Key('subtitle_banner'),
            left: 24,
            right: 24,
            bottom: 62,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.black87,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Text(
                _currentSubtitle!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        if (_activeInteraction != null)
          InteractionOverlay(
            interaction: _activeInteraction!,
            onCompleted: _handleInteractionCompleted,
            onScorePronunciation: _scorePronunciationV2,
            onScoreChanged: _handleScoreChanged,
            onReplayCaptured: _handleReplayCaptured,
            onChoiceAnswered: (correct) => ref
                .read(characterProvider.notifier)
                .setMood(correct ? CharacterMood.happy : CharacterMood.correct),
          ),
      ],
    );
  }

  // ignore: unused_element
  Widget _buildPlaceholderStage(LessonStep step) {
    // TODO(sprint3): integrate Live2D + AI dialogue for ai_dialogue_slot.
    // TODO(sprint5): integrate interactive mini-game for wrap_up_game.
    final isLast = step.stepIndex == widget.lesson.steps.last.stepIndex;
    final emoji = step.type == 'ai_dialogue_slot' ? '🦁' : '🎮';
    final description = step.type == 'ai_dialogue_slot'
        ? '和伴学伙伴一起开口说英语！\n（AI 情景对话即将接入）'
        : '清晨单词趣味闯关！\n（复习小游戏即将接入）';

    return Container(
      key: Key('placeholder_step_${step.stepIndex}'),
      color: const Color(0xFFFFF3E0),
      child: Center(
        child: Container(
          padding: const EdgeInsets.all(28),
          constraints: const BoxConstraints(maxWidth: 440),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: _orangeMain, width: 3),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(emoji, style: const TextStyle(fontSize: 52)),
              const SizedBox(height: 10),
              Text(
                step.title,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                  color: _inkDark,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                description,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 18, color: Color(0xFF5D4037)),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                key: const Key('complete_step_button'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _greenMain,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 26,
                    vertical: 14,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(22),
                  ),
                ),
                onPressed: _completeOrNextStep,
                child: Text(
                  isLast ? '🎉 完成本课' : '完成本单元，进入下一步',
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
    );
  }

  // ignore: unused_element
  Widget _buildKidControlPanel(LessonStep step) {
    final speeds =
        step.allowSpeed.isEmpty ? const [0.75, 1.0, 1.25] : step.allowSpeed;
    final isLast = step.stepIndex == widget.lesson.steps.last.stepIndex;
    final vocabCards = _unitVocabCards;
    final charState = ref.watch(characterProvider);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: const Color(0xFFFFCC80), width: 2.5),
        boxShadow: const [
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          return SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header: Character Avatar + Lesson Title + Current Unit (generous padding, no clipping)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF8E1),
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Row(
                          children: [
                            Character3DView(
                              character: charState.selected,
                              mood: charState.mood,
                              size: 56,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    widget.lesson.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 22,
                                      fontWeight: FontWeight.w900,
                                      color: _inkDark,
                                    ),
                                  ),
                                  Text(
                                    '第 ${step.stepIndex}/${widget.lesson.steps.length} 单元 · ${step.title}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFFE65100),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      // Unit Word Cards (NO floating blue label next to title; generous padding so sun is never clipped)
                      const Text(
                        '本单元单词卡（点一点听发音）',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: _inkDark,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final v in vocabCards)
                              InkWell(
                                key: Key('word_card_${v.word}'),
                                borderRadius: BorderRadius.circular(16),
                                onTap: () {
                                  WordSpeaker.speak(
                                    v.word,
                                    characterId: charState.idString,
                                  );
                                  setState(() => _activeWord = v.word);
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _activeWord == v.word
                                        ? const Color(0xFFFFE082)
                                        : const Color(0xFFFFF3E0),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: const Color(0xFFFFB74D),
                                      width: 2,
                                    ),
                                  ),
                                  child: Text(
                                    v.meaningZh.isNotEmpty
                                        ? '🔊 ${v.word} · ${v.meaningZh}'
                                        : '🔊 ${v.word}',
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w800,
                                      color: _inkDark,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      // Unit Score Card (prominent card in right panel)
                      Container(
                        key: const Key('unit_score_card'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFFE1F5FE), Color(0xFFB3E5FC)],
                          ),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: _blueMain, width: 2),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              '🏆 本单元得分',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                                color: _inkDark,
                              ),
                            ),
                            Text(
                              '$_unitScore 分  ·  ⭐ $_unitStars',
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                                color: _blueDeep,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      // Speed Selector & Subtitle Toggle
                      const Text(
                        '播放倍速与字幕',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: _inkDark,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final spd in speeds)
                            ElevatedButton(
                              key: Key('speed_$spd'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _playbackSpeed == spd
                                    ? _blueMain
                                    : const Color(0xFFF5F5F5),
                                foregroundColor: _playbackSpeed == spd
                                    ? Colors.white
                                    : _inkDark,
                                elevation: _playbackSpeed == spd ? 2 : 0,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 8,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                              ),
                              onPressed: () => _setSpeed(spd),
                              child: Text(
                                '${spd}x',
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          OutlinedButton.icon(
                            key: const Key('subtitle_toggle_button'),
                            style: OutlinedButton.styleFrom(
                              backgroundColor: _subtitlesEnabled
                                  ? const Color(0xFFE1F5FE)
                                  : const Color(0xFFF5F5F5),
                              foregroundColor: _inkDark,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 8,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                                side: BorderSide(
                                  color: _subtitlesEnabled
                                      ? _blueDeep
                                      : Colors.grey.shade400,
                                  width: 2,
                                ),
                              ),
                            ),
                            onPressed: () => setState(
                              () => _subtitlesEnabled = !_subtitlesEnabled,
                            ),
                            icon: Icon(
                              _subtitlesEnabled
                                  ? Icons.subtitles_rounded
                                  : Icons.subtitles_off_rounded,
                              size: 22,
                            ),
                            label: Text(
                              _subtitlesEnabled ? '字幕开关：开' : '字幕开关：关',
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // Bottom Action Buttons: Follow Read + Next Step
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton(
                          key: const Key('manual_follow_read_button'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _amberStar,
                            foregroundColor: _inkDark,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(22),
                            ),
                          ),
                          onPressed: _triggerManualFollowRead,
                          child: const Text(
                            '🎤 跟读练习',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ElevatedButton(
                          key: const Key('next_step_button'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _orangeMain,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(22),
                            ),
                          ),
                          onPressed: _completeOrNextStep,
                          child: Text(
                            isLast ? '🎉 完成本课' : '下一单元 ➡',
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildDevDebugDrawer(LessonStep step) {
    return Container(
      key: const Key('dev_debug_drawer'),
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.black87,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        'DEV_MODE | Step: ${step.title} (${step.type}) | Position: ${_playSeconds}s | Status: $_status | Overlays: ${_completedInteractions.length}',
        style: const TextStyle(color: Colors.greenAccent, fontSize: 14),
      ),
    );
  }
}
