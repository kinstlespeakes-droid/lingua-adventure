import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lingua_adventure_app/core/api/api_client.dart';
import 'package:lingua_adventure_app/core/storage/homework_storage_service.dart';
import 'package:lingua_adventure_app/core/storage/progress_storage_service.dart';
import 'package:lingua_adventure_app/core/storage/secure_storage_service.dart';
import 'package:lingua_adventure_app/core/storage/star_ledger_service.dart';
import 'package:lingua_adventure_app/features/album/word_album_page.dart';
import 'package:lingua_adventure_app/features/album/word_album_service.dart';
import 'package:lingua_adventure_app/features/character/character_provider.dart';
import 'package:lingua_adventure_app/features/dialogue/dialogue_page.dart';
import 'package:lingua_adventure_app/features/dialogue/dialogue_storage_service.dart';
import 'package:lingua_adventure_app/features/game/word_match_game_page.dart';
import 'package:lingua_adventure_app/features/homework/homework_page.dart';
import 'package:lingua_adventure_app/features/lesson/interaction_overlay.dart';
import 'package:lingua_adventure_app/features/lesson/lesson_models.dart';
import 'package:lingua_adventure_app/features/lesson/lesson_player_page.dart';
import 'package:lingua_adventure_app/features/lesson/replay_storage_service.dart';
import 'package:lingua_adventure_app/features/lesson/vtt_parser.dart';
import 'package:lingua_adventure_app/features/parent/parent_report_page.dart';
import 'package:lingua_adventure_app/features/quests/daily_quests_service.dart';
import 'package:lingua_adventure_app/features/replay/replay_page.dart';
import 'package:lingua_adventure_app/features/star_zone/star_zone_page.dart';
import 'package:lingua_adventure_app/main.dart';
import 'package:material_ui/material_ui.dart';

class _FakeTokenStorage implements TokenStorage {
  _FakeTokenStorage({this.valid = false});

  bool valid;
  String? token;

  @override
  Future<void> clearSession() async {
    token = null;
    valid = false;
  }

  @override
  Future<bool> hasValidToken() async => valid;

  @override
  Future<String?> readToken() async => token;

  @override
  Future<void> saveSession({
    required String token,
    required int expiresAtEpoch,
  }) async {
    this.token = token;
    valid = true;
  }
}

class _FakeProgressStorage implements ProgressStorage {
  final Map<String, LessonProgressData> _data = {};

  @override
  LessonProgressData getProgress(String lessonId) =>
      _data[lessonId] ?? LessonProgressData.initial();

  @override
  Future<void> saveProgress(
    String lessonId,
    LessonProgressData progress,
  ) async {
    _data[lessonId] = progress;
  }
}

class _FakeHomeworkStorage implements HomeworkStorage {
  HomeworkState _state = HomeworkState.initial();

  @override
  HomeworkState loadState() => _state;

  @override
  Future<void> saveState(HomeworkState state) async {
    _state = state;
  }
}

class _FakeCharacterStorage implements CharacterStorage {
  CharacterId _id = CharacterId.milo;

  @override
  CharacterId loadSelected() => _id;

  @override
  Future<void> saveSelected(CharacterId id) async {
    _id = id;
  }
}

class _FakeReplayStorage implements ReplayStorage {
  _FakeReplayStorage([List<LocalReplayClip>? initial])
      : _clips = List<LocalReplayClip>.from(initial ?? const []);

  List<LocalReplayClip> _clips;

  @override
  List<LocalReplayClip> loadClips() => List<LocalReplayClip>.from(_clips);

  @override
  Future<void> saveClips(List<LocalReplayClip> clips) async {
    _clips = List<LocalReplayClip>.from(clips);
  }
}

class _FakeStarLedgerStorage implements StarLedgerStorage {
  StarLedgerState _state = StarLedgerState.initial();

  @override
  StarLedgerState loadState() => _state;

  @override
  Future<void> saveState(StarLedgerState state) async {
    _state = state;
  }
}

class _FakeWordAlbumStorage implements WordAlbumStorage {
  WordAlbumState _state = const WordAlbumState(
    collectedWords: {},
    completedLessonAlbums: {},
  );

  @override
  WordAlbumState loadState() => _state;

  @override
  Future<void> saveState(WordAlbumState state) async {
    _state = state;
  }
}

class _FakeDailyQuestsStorage implements DailyQuestsStorage {
  DailyQuestsState _state = DailyQuestsState(
    dateKey: todayDateKey(),
    quests: buildDailyQuestsForDate(todayDateKey()),
    rewardClaimedToday: false,
    streakDays: 0,
    lastCompletedDate: null,
  );

  @override
  DailyQuestsState loadState() => _state;

  @override
  Future<void> saveState(DailyQuestsState state) async {
    _state = state;
  }
}

class _FakeDialogueStorage implements DialogueStorage {
  final Map<String, List<DialogueMessage>> _history = {};

  @override
  List<DialogueMessage> loadHistory(String characterId) =>
      List<DialogueMessage>.from(_history[characterId] ?? const []);

  @override
  Future<void> saveHistory(
    String characterId,
    List<DialogueMessage> messages,
  ) async {
    _history[characterId] = List<DialogueMessage>.from(messages);
  }
}

class _FakeApiClient extends ApiClient {
  _FakeApiClient({required super.tokenStorage});

  @override
  Future<Map<String, dynamic>> getCourseLevels() async {
    return {
      'levels': [
        {
          'level': 'L1',
          'title': 'Level 1 - Starter',
          'lessons': [
            {
              'id': 'L1_01',
              'level': 'L1',
              'title': 'Hello Milo',
              'lesson_type': 'standard_25m',
              'duration': 1500,
            },
            {
              'id': 'L1_02',
              'level': 'L1',
              'title': "Milo's Morning",
              'lesson_type': 'micro_10m',
              'duration': 600,
            },
          ],
        },
      ],
    };
  }

  @override
  Future<Map<String, dynamic>> updateLessonProgress({
    required String lessonId,
    required int currentStep,
    required int playSeconds,
    required List<String> completedInteractions,
    required String status,
  }) async {
    return {
      'current_step': currentStep,
      'play_seconds': playSeconds,
      'completed_interactions': completedInteractions,
      'status': status,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    };
  }

  @override
  Future<Map<String, dynamic>> scorePronunciation({
    required String targetText,
    required int audioDurationMs,
  }) async {
    return {
      'score': 90,
      'stars': 3,
      'passed': true,
      'feedback': '太棒了！',
    };
  }

  @override
  Future<Map<String, dynamic>> chatDialogue({
    required String lessonId,
    required String characterId,
    required String text,
  }) async {
    if (characterId == 'luna') {
      return {
        'ai_text':
            "Meow~ 'Sun' means the warm morning sun. sun 就是温暖的太阳，跟 Luna 一起轻声读一遍吧~",
      };
    }
    return {
      'ai_text': 'Roar! The sun is bright and warm! 太阳公公每天早上照亮我们哦！',
    };
  }

  @override
  Future<Map<String, dynamic>> synthesizeTTS({
    required String characterId,
    required String text,
  }) async {
    return {
      'audio_url': 'http://localhost:8080/static/audio/$characterId/sun.wav',
      'voice_id':
          characterId == 'luna' ? 'zh-CN-XiaoxiaoNeural' : 'en-US-GuyNeural',
      'gender': characterId == 'luna' ? 'female' : 'male',
      'rate': characterId == 'luna' ? 0.9 : 1.0,
    };
  }
}

void main() {
  test('VttParser parses inline WebVTT cues and resolves subtitleAt', () {
    const raw = '''WEBVTT

00:00:00.000 --> 00:00:04.500
Hello! Look at Milo.

00:00:04.500 --> 00:00:10.000
Milo waves his hand.
''';
    final cues = VttParser.parse(raw);
    expect(cues.length, 2);
    expect(
      VttParser.subtitleAt(cues, const Duration(seconds: 2)),
      'Hello! Look at Milo.',
    );
    expect(
      VttParser.subtitleAt(cues, const Duration(seconds: 6)),
      'Milo waves his hand.',
    );
    expect(
      VttParser.subtitleAt(cues, const Duration(seconds: 12)),
      isNull,
    );
  });

  test('LessonDetail.fromJson parses Schema V1 snake_case contract', () {
    final detail = LessonDetail.fromJson({
      'schema_version': '1.0',
      'id': 'L1_01',
      'level': 'L1',
      'title': 'Hello Milo',
      'lesson_type': 'standard_25m',
      'duration': 1500,
      'video_url': 'https://test-streams.mux.dev/x36xhzz/x36xhzz.m3u8',
      'steps': [
        {
          'step_index': 1,
          'step_id': 'L1_01_S1',
          'type': 'warmup_video',
          'title': '1. Warm Up',
          'duration': 300,
          'resource_url': 'https://test-streams.mux.dev/x36xhzz/x36xhzz.m3u8',
          'interactions': [],
        },
      ],
      'progress': {
        'current_step': 1,
        'play_seconds': 5,
        'completed_interactions': ['INT_1'],
        'status': 'in_progress',
        'updated_at': '2026-12-10T12:00:00Z',
      },
    });

    expect(detail.schemaVersion, '1.0');
    expect(detail.lessonType, 'standard_25m');
    expect(detail.progress.playSeconds, 5);
    expect(detail.steps.first.stepId, 'L1_01_S1');
  });

  test('ProgressStorage saves and restores lesson progress', () async {
    final storage = _FakeProgressStorage();
    await storage.saveProgress(
      'L1_01',
      const LessonProgressData(
        currentStep: 2,
        playSeconds: 42,
        completedInteractions: ['INT_1'],
        status: 'in_progress',
        updatedAt: '2026-12-10T12:00:00Z',
      ),
    );
    final loaded = storage.getProgress('L1_01');
    expect(loaded.currentStep, 2);
    expect(loaded.playSeconds, 42);
    expect(loaded.completedInteractions, ['INT_1']);
  });

  testWidgets(
      'InteractionOverlay follow_read falls back to fallback_choice after 2 <60 scores',
      (tester) async {
    String? completedId;
    const interaction = StepInteraction(
      interactionId: 'INT_L1_02_W1',
      triggerAtSec: 10,
      pauseVideo: true,
      overlayType: 'follow_read',
      stayTimeoutSec: 25,
      knowledgeId: 'V_SUN',
      targetText: 'sun',
      maxAsrFailBeforeFallback: 2,
      fallbackChoice: FallbackChoice(
        questionText: 'Tap the word for 太阳:',
        options: [
          ChoiceOption(
            id: 'w_sun',
            label: 'sun (太阳)',
            isCorrect: true,
          ),
          ChoiceOption(
            id: 'w_milk',
            label: 'milk (牛奶)',
            isCorrect: false,
          ),
        ],
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: InteractionOverlay(
            interaction: interaction,
            onCompleted: (id) => completedId = id,
            onScorePronunciation: (_, __) async => const SpeechScoreResult(
              score: 46,
              stars: 0,
              passed: false,
              feedback: '再读一次哦！',
              wordFeedback: [
                WordScoreFeedback(word: 'sun', color: 'red', score: 46),
              ],
            ),
          ),
        ),
      ),
    );

    expect(find.text('sun'), findsOneWidget);
    expect(find.byKey(const Key('mic_hold_button')), findsOneWidget);

    // 1st <60 score via press & release -> stays in follow_read with red word feedback
    final micFinder = find.byKey(const Key('mic_hold_button'));
    final center = tester.getCenter(micFinder);
    final g1 = await tester.startGesture(center);
    await tester.pump(const Duration(milliseconds: 200));
    await g1.up();
    await tester.pump();
    expect(find.textContaining('再读一次'), findsOneWidget);
    expect(find.text('sun (46)'), findsOneWidget);
    expect(find.byKey(const Key('mic_hold_button')), findsOneWidget);

    // 2nd consecutive <60 score -> automatically switches to fallback_choice
    final g2 = await tester.startGesture(center);
    await tester.pump(const Duration(milliseconds: 200));
    await g2.up();
    await tester.pump();
    expect(find.text('Tap the word for 太阳:'), findsOneWidget);

    // Tap correct fallback option -> completes interaction
    await tester.tap(find.byKey(const Key('choice_w_sun')));
    await tester.pump(const Duration(milliseconds: 400));
    expect(completedId, 'INT_L1_02_W1');
  });

  testWidgets('LessonPlayerShell switches steps, toggles subtitles, and supports 1.25x & manual follow-read',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final fakeTokens = _FakeTokenStorage(valid: true);
    final fakeProgress = _FakeProgressStorage();
    final lesson = LessonDetail(
      schemaVersion: '1.0',
      id: 'L1_02',
      level: 'L1',
      title: "Milo's Morning",
      lessonType: 'standard_25m',
      duration: 1500,
      videoUrl: '',
      steps: const [
        LessonStep(
          stepIndex: 1,
          stepId: 'S4',
          type: 'ai_dialogue_slot',
          title: '4. 情景对话',
          duration: 300,
          allowSpeed: [0.75, 1.0, 1.25],
        ),
        LessonStep(
          stepIndex: 2,
          stepId: 'S5',
          type: 'wrap_up_game',
          title: '5. 游戏复习',
          duration: 300,
          allowSpeed: [0.75, 1.0, 1.25],
        ),
      ],
      progress: LessonProgressData.initial(),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          tokenStorageProvider.overrideWithValue(fakeTokens),
          progressStorageProvider.overrideWithValue(fakeProgress),
          characterStorageProvider.overrideWithValue(_FakeCharacterStorage()),
          starLedgerStorageProvider.overrideWithValue(_FakeStarLedgerStorage()),
          wordAlbumStorageProvider.overrideWithValue(_FakeWordAlbumStorage()),
          dailyQuestsStorageProvider.overrideWithValue(_FakeDailyQuestsStorage()),
          apiClientProvider.overrideWithValue(
            _FakeApiClient(tokenStorage: fakeTokens),
          ),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: LessonPlayerShell(lesson: lesson),
          ),
        ),
      ),
    );

    expect(find.byKey(const Key('placeholder_step_1')), findsOneWidget);
    // Engineering debug texts hidden by default
    expect(find.byKey(const Key('dev_debug_drawer')), findsNothing);
    expect(find.textContaining('Completed overlays:'), findsNothing);

    // Subtitle toggle works
    expect(find.text('字幕开关：开'), findsOneWidget);
    await tester.tap(find.byKey(const Key('subtitle_toggle_button')));
    await tester.pump();
    expect(find.text('字幕开关：关'), findsOneWidget);

    // 1.25x speed button exists and responds
    expect(find.byKey(const Key('speed_1.25')), findsOneWidget);
    await tester.tap(find.byKey(const Key('speed_1.25')));
    await tester.pump();

    // Unit word cards & unit score card exist
    expect(find.byKey(const Key('word_card_sun')), findsOneWidget);
    expect(find.byKey(const Key('word_card_morning')), findsOneWidget);
    expect(find.byKey(const Key('unit_score_card')), findsOneWidget);
    expect(find.text('🏆 本单元得分'), findsOneWidget);

    // Tap Step 2 in navigation bar
    await tester.tap(find.byKey(const Key('step_tab_2')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('placeholder_step_2')), findsOneWidget);
  });

  testWidgets('GoRouter skips LoginPage when valid JWT exists', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final fakeTokens = _FakeTokenStorage(valid: true);
    final fakeProgress = _FakeProgressStorage();
    final fakeHw = _FakeHomeworkStorage();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          tokenStorageProvider.overrideWithValue(fakeTokens),
          progressStorageProvider.overrideWithValue(fakeProgress),
          homeworkStorageProvider.overrideWithValue(fakeHw),
          characterStorageProvider.overrideWithValue(_FakeCharacterStorage()),
          starLedgerStorageProvider.overrideWithValue(_FakeStarLedgerStorage()),
          wordAlbumStorageProvider.overrideWithValue(_FakeWordAlbumStorage()),
          dailyQuestsStorageProvider.overrideWithValue(_FakeDailyQuestsStorage()),
          apiClientProvider.overrideWithValue(
            _FakeApiClient(tokenStorage: fakeTokens),
          ),
        ],
        child: const LinguaAdventureApp(),
      ),
    );

    await tester.pumpAndSettle();
    expect(find.text('Hi，小朋友，今天继续去农场吧！'), findsOneWidget);
    expect(find.text('▶ 开始学习'), findsOneWidget);
    expect(find.byKey(const Key('home_teacher_3d')), findsOneWidget);
    expect(find.byKey(const Key('home_continue_learn_btn')), findsOneWidget);
    expect(find.byKey(const Key('home_today_tasks_bar')), findsOneWidget);
    expect(find.byKey(const Key('home_star_badge')), findsOneWidget);
    expect(find.byKey(const Key('home_paradise_btn')), findsOneWidget);
    expect(find.textContaining('预计 25 分钟'), findsOneWidget);
    expect(find.textContaining('00:00'), findsNothing);
    expect(find.byKey(const Key('login_button')), findsNothing);

    // Switch to Courses tab -> Level 1 + Level 2 Locked + Homework
    await tester.tap(find.byKey(const Key('bottom_nav_1')));
    await tester.pumpAndSettle();
    expect(find.text('Level 1 - Starter'), findsOneWidget);
    expect(find.text('即将上线'), findsOneWidget);
    expect(find.text('我的作业'), findsOneWidget);
    expect(find.text('今日 3 个任务'), findsOneWidget);

    // Switch to Mine tab -> Long-press Parent Gate -> Arithmetic 3+5=8 -> Parent Report
    await tester.tap(find.byKey(const Key('bottom_nav_4')));
    await tester.pumpAndSettle();
    await tester.longPress(find.byKey(const Key('parent_gate_button')));
    await tester.pumpAndSettle();
    expect(find.text('🛡️ 家长验证'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('parent_gate_input')), '8');
    await tester.tap(find.byKey(const Key('parent_gate_confirm')));
    await tester.pumpAndSettle();
    expect(find.text('家长学习报告'), findsOneWidget);
  });

  testWidgets('HomePage advances continue banner to L1_02 when L1_01 is completed',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final fakeTokens = _FakeTokenStorage(valid: true);
    final fakeProgress = _FakeProgressStorage();
    await fakeProgress.saveProgress(
      'L1_01',
      const LessonProgressData(
        currentStep: 5,
        playSeconds: 480,
        completedInteractions: ['INT_L1_01_Q1', 'INT_L1_01_F1'],
        status: 'completed',
        updatedAt: '2026-12-10T12:00:00Z',
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          tokenStorageProvider.overrideWithValue(fakeTokens),
          progressStorageProvider.overrideWithValue(fakeProgress),
          homeworkStorageProvider.overrideWithValue(_FakeHomeworkStorage()),
          characterStorageProvider.overrideWithValue(_FakeCharacterStorage()),
          starLedgerStorageProvider.overrideWithValue(_FakeStarLedgerStorage()),
          wordAlbumStorageProvider.overrideWithValue(_FakeWordAlbumStorage()),
          dailyQuestsStorageProvider.overrideWithValue(_FakeDailyQuestsStorage()),
          apiClientProvider.overrideWithValue(
            _FakeApiClient(tokenStorage: fakeTokens),
          ),
        ],
        child: const LinguaAdventureApp(),
      ),
    );

    await tester.pumpAndSettle();
    expect(find.text("L1_02 · Milo's Morning"), findsOneWidget);
    expect(find.textContaining('预计 10 分钟'), findsOneWidget);
    await tester.tap(find.byKey(const Key('bottom_nav_1')));
    await tester.pumpAndSettle();
    expect(find.text('已学 1/12 课'), findsOneWidget);
  });

  testWidgets('HomeworkPage completes 3 questions, records wrong items, and updates HomePage to 已完成 3/3',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final fakeTokens = _FakeTokenStorage(valid: true);
    final fakeProgress = _FakeProgressStorage();
    final fakeHw = _FakeHomeworkStorage();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          tokenStorageProvider.overrideWithValue(fakeTokens),
          progressStorageProvider.overrideWithValue(fakeProgress),
          homeworkStorageProvider.overrideWithValue(fakeHw),
          characterStorageProvider.overrideWithValue(_FakeCharacterStorage()),
          apiClientProvider.overrideWithValue(
            _FakeApiClient(tokenStorage: fakeTokens),
          ),
        ],
        child: MaterialApp(
          home: HomeworkPage(
            onScoreSpeech: (_, __) async => const SpeechScoreResult(
              score: 92,
              stars: 3,
              passed: true,
              feedback: '太棒了！',
            ),
          ),
        ),
      ),
    );

    // Verify Q1 has no English leak and wrong book starts at 0
    expect(find.text('错题本 (0)'), findsOneWidget);
    expect(find.text('听发音'), findsOneWidget);
    expect(find.text('太阳'), findsOneWidget);
    expect(find.text('牛奶'), findsOneWidget);
    expect(find.text('刷牙'), findsOneWidget);
    expect(find.text('早上'), findsOneWidget);
    expect(find.textContaining('sun'), findsNothing);
    expect(find.textContaining('milk'), findsNothing);
    expect(find.textContaining('brush'), findsNothing);
    expect(find.textContaining('morning'), findsNothing);
    expect(find.textContaining('月亮'), findsNothing);

    // Q1: intentionally tap wrong option ("牛奶") -> goes to 错题本 (1)
    await tester.tap(find.byKey(const Key('q1_opt_milk')));
    await tester.pump();
    expect(find.text('错题本 (1)'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pumpAndSettle();

    // Q2: press & release mic button -> 92分 pass
    final micFinder = find.byKey(const Key('hw_mic_hold_button'));
    expect(micFinder, findsOneWidget);
    final g = await tester.startGesture(tester.getCenter(micFinder));
    await tester.pump(const Duration(milliseconds: 200));
    await g.up();
    await tester.pump(const Duration(milliseconds: 900));
    await tester.pumpAndSettle();

    // Q3: tap 'u' for s_n -> sun
    await tester.tap(find.byKey(const Key('q3_letter_u')));
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pumpAndSettle();

    // Summary card shows 错题本 entry, 2/3 score (67分), and totalStars=20 (15+5)
    expect(find.byKey(const Key('homework_summary_card')), findsOneWidget);
    expect(find.textContaining('综合得分：67 分'), findsOneWidget);
    expect(find.textContaining('总计 ⭐ 20 颗'), findsOneWidget);
    expect(find.textContaining('已收入错题本（1 题）'), findsOneWidget);
    expect(fakeHw.loadState().isAllCompleted, isTrue);
    expect(fakeHw.loadState().totalStars, 20);
    expect(fakeHw.loadState().starsRewarded, isTrue);

    // Redo homework -> stars do NOT accumulate again (stays 20)
    await tester.tap(find.text('再做一遍'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('q1_opt_sun')));
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pumpAndSettle();
    final g2 = await tester.startGesture(
      tester.getCenter(find.byKey(const Key('hw_mic_hold_button'))),
    );
    await tester.pump(const Duration(milliseconds: 200));
    await g2.up();
    await tester.pump(const Duration(milliseconds: 900));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('q3_letter_u')));
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pumpAndSettle();
    expect(fakeHw.loadState().totalStars, 20);
  });

  testWidgets('Character switch to Luna isolates dialogue history and replies in Luna tone',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final fakeTokens = _FakeTokenStorage(valid: true);
    final fakeChar = _FakeCharacterStorage();
    final fakeDialogue = _FakeDialogueStorage();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          tokenStorageProvider.overrideWithValue(fakeTokens),
          characterStorageProvider.overrideWithValue(fakeChar),
          dialogueStorageProvider.overrideWithValue(fakeDialogue),
          starLedgerStorageProvider.overrideWithValue(_FakeStarLedgerStorage()),
          dailyQuestsStorageProvider.overrideWithValue(_FakeDailyQuestsStorage()),
          apiClientProvider.overrideWithValue(
            _FakeApiClient(tokenStorage: fakeTokens),
          ),
        ],
        child: const MaterialApp(home: DialoguePage()),
      ),
    );

    // Send a message to Milo first
    await tester.enterText(
      find.byKey(const Key('dialogue_text_input')),
      'What is sun?',
    );
    await tester.tap(find.byKey(const Key('dialogue_send_button')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Roar!'), findsWidgets);

    // Switch to Luna -> Milo history disappears, Luna greeting shows first
    await tester.tap(find.byKey(const Key('switch_luna')));
    await tester.pumpAndSettle();
    expect(fakeChar.loadSelected(), CharacterId.luna);
    expect(find.textContaining('Roar!'), findsNothing);
    expect(find.textContaining('我是温柔的 Luna 老师'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('dialogue_text_input')),
      'What is sun?',
    );
    await tester.tap(find.byKey(const Key('dialogue_send_button')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Meow~'), findsWidgets);
  });

  testWidgets('WordMatchGamePanel triggers Combo on consecutive matches and finishes round',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final fakeTokens = _FakeTokenStorage(valid: true);
    final fakeHw = _FakeHomeworkStorage();
    final fakeChar = _FakeCharacterStorage();
    await fakeChar.saveSelected(CharacterId.luna);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          tokenStorageProvider.overrideWithValue(fakeTokens),
          homeworkStorageProvider.overrideWithValue(fakeHw),
          characterStorageProvider.overrideWithValue(fakeChar),
          starLedgerStorageProvider.overrideWithValue(_FakeStarLedgerStorage()),
          wordAlbumStorageProvider.overrideWithValue(_FakeWordAlbumStorage()),
          dailyQuestsStorageProvider.overrideWithValue(_FakeDailyQuestsStorage()),
          apiClientProvider.overrideWithValue(
            _FakeApiClient(tokenStorage: fakeTokens),
          ),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: WordMatchGamePanel(onBackToLearn: () {}),
          ),
        ),
      ),
    );

    expect(find.textContaining('Luna 女声'), findsOneWidget);
    expect(find.text('太阳'), findsOneWidget);
    expect(find.text('早上'), findsOneWidget);
    expect(find.text('牛奶'), findsOneWidget);
    expect(find.text('刷牙'), findsOneWidget);
    expect(find.text('sun'), findsNothing);
    expect(find.text('morning'), findsNothing);
    expect(find.text('milk'), findsNothing);
    expect(find.text('brush'), findsNothing);

    // Queue is: sun, morning, milk, brush, sun, morning
    await tester.tap(find.byKey(const Key('game_card_sun')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('game_card_morning')));
    await tester.pump();
    expect(find.byKey(const Key('game_combo_badge')), findsOneWidget);

    await tester.tap(find.byKey(const Key('game_card_milk')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('game_card_brush')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('game_card_sun')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('game_card_morning')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('game_summary_card')), findsOneWidget);
    expect(fakeHw.loadState().totalStars, greaterThan(15));
  });

  testWidgets('GoRouter shows LoginPage when no valid JWT exists',
      (tester) async {
    final fakeTokens = _FakeTokenStorage(valid: false);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          tokenStorageProvider.overrideWithValue(fakeTokens),
          apiClientProvider.overrideWithValue(
            _FakeApiClient(tokenStorage: fakeTokens),
          ),
        ],
        child: const LinguaAdventureApp(),
      ),
    );

    await tester.pumpAndSettle();
    expect(find.byKey(const Key('login_button')), findsOneWidget);
  });

  testWidgets('ReplayListPage lists local clips, deletes clip, and has no upload/share',
      (tester) async {
    final fakeReplay = _FakeReplayStorage(const [
      LocalReplayClip(
        id: 'clip_1',
        lessonId: 'L1_03',
        lessonTitle: 'Farm Animals',
        stepTitle: '句型跟读',
        targetText: 'cow',
        score: 86,
        durationMs: 1200,
        createdAt: '2026-12-10T10:00:00Z',
      ),
    ]);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          replayStorageProvider.overrideWithValue(fakeReplay),
          characterStorageProvider.overrideWithValue(_FakeCharacterStorage()),
        ],
        child: const MaterialApp(home: ReplayListPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Farm Animals'), findsOneWidget);
    expect(find.textContaining('cow'), findsOneWidget);
    expect(find.textContaining('上传'), findsNothing);
    expect(find.textContaining('分享'), findsNothing);

    await tester.tap(find.byKey(const Key('delete_replay_clip_1')));
    await tester.pumpAndSettle();

    expect(find.text('还没有本地跟读回放哦'), findsOneWidget);
  });

  testWidgets('ParentReportPage shows consistent stars and only shows pronunciation when recorded',
      (tester) async {
    final fakeTokens = _FakeTokenStorage(valid: true);
    final fakeHw = _FakeHomeworkStorage();
    await fakeHw.saveState(
      const HomeworkState(
        completedCount: 3,
        totalCount: 3,
        lastScore: 100,
        earnedStars: 5,
        totalStars: 20,
        starsRewarded: true,
        wrongItems: [],
        completedLessonIds: ['L1_02'],
      ),
    );
    final fakeProgress = _FakeProgressStorage();
    await fakeProgress.saveProgress(
      'L1_01',
      LessonProgressData(
        currentStep: 5,
        playSeconds: 600,
        completedInteractions: const [],
        status: 'completed',
        updatedAt: DateTime.now().toUtc().toIso8601String(),
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          tokenStorageProvider.overrideWithValue(fakeTokens),
          apiClientProvider.overrideWithValue(
            _FakeApiClient(tokenStorage: fakeTokens),
          ),
          progressStorageProvider.overrideWithValue(fakeProgress),
          homeworkStorageProvider.overrideWithValue(fakeHw),
          characterStorageProvider.overrideWithValue(_FakeCharacterStorage()),
          starLedgerStorageProvider.overrideWithValue(_FakeStarLedgerStorage()),
          wordAlbumStorageProvider.overrideWithValue(_FakeWordAlbumStorage()),
          replayStorageProvider.overrideWithValue(_FakeReplayStorage()),
        ],
        child: const MaterialApp(home: ParentReportPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('⭐ 20 颗'), findsOneWidget);
    expect(find.text('1 / 12 节'), findsOneWidget);
    expect(find.text('1 节'), findsWidgets);
    expect(find.text('100 分'), findsOneWidget);
    expect(find.textContaining('0 题'), findsOneWidget);
    // No pronunciation records yet -> section must not be shown
    expect(find.text('🎤 发音跟读记录'), findsNothing);
  });

  testWidgets('StarZonePage shows balance and unlocks Bruno when stars >= 30',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 2000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final fakeTokens = _FakeTokenStorage(valid: true);
    final fakeHw = _FakeHomeworkStorage();
    await fakeHw.saveState(
      const HomeworkState(
        completedCount: 3,
        totalCount: 3,
        lastScore: 100,
        earnedStars: 5,
        totalStars: 30,
        starsRewarded: true,
        wrongItems: [],
        completedLessonIds: ['L1_02'],
      ),
    );
    final fakeLedger = _FakeStarLedgerStorage();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          tokenStorageProvider.overrideWithValue(fakeTokens),
          apiClientProvider.overrideWithValue(
            _FakeApiClient(tokenStorage: fakeTokens),
          ),
          homeworkStorageProvider.overrideWithValue(fakeHw),
          characterStorageProvider.overrideWithValue(_FakeCharacterStorage()),
          starLedgerStorageProvider.overrideWithValue(fakeLedger),
        ],
        child: const MaterialApp(home: StarZonePage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('当前余额：⭐ 30 颗星星'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byKey(const Key('buy_char_bruno')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const Key('buy_char_bruno')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm_spend_stars_btn')));
    await tester.pumpAndSettle();

    expect(fakeHw.loadState().totalStars, 0);
    expect(fakeLedger.loadState().unlockedItems.contains('bruno'), isTrue);
    expect(fakeLedger.loadState().todaySpent, 30);
  });

  testWidgets('Locked teachers have free voice preview and parent test switch unlocks without spending stars',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 2000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final fakeTokens = _FakeTokenStorage(valid: true);
    final fakeHw = _FakeHomeworkStorage();
    await fakeHw.saveState(
      const HomeworkState(
        completedCount: 3,
        totalCount: 3,
        lastScore: 100,
        earnedStars: 5,
        totalStars: 27,
        starsRewarded: true,
        wrongItems: [],
        completedLessonIds: ['L1_02'],
      ),
    );
    final fakeLedger = _FakeStarLedgerStorage();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          tokenStorageProvider.overrideWithValue(fakeTokens),
          apiClientProvider.overrideWithValue(
            _FakeApiClient(tokenStorage: fakeTokens),
          ),
          homeworkStorageProvider.overrideWithValue(fakeHw),
          characterStorageProvider.overrideWithValue(_FakeCharacterStorage()),
          starLedgerStorageProvider.overrideWithValue(fakeLedger),
        ],
        child: const MaterialApp(home: StarZonePage()),
      ),
    );
    await tester.pumpAndSettle();

    for (final id in ['bruno', 'ruby', 'ollie', 'mia']) {
      expect(find.byKey(Key('preview_voice_$id')), findsOneWidget);
    }
    await tester.scrollUntilVisible(
      find.byKey(const Key('preview_voice_bruno')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const Key('preview_voice_bruno')));
    await tester.pumpAndSettle();
    expect(fakeHw.loadState().totalStars, 27);
    expect(fakeLedger.loadState().unlockedItems.contains('bruno'), isFalse);

    final container = ProviderScope.containerOf(
      tester.element(find.byType(StarZonePage)),
    );
    await container.read(parentTestUnlockAllProvider.notifier).setEnabled(true);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('buy_char_bruno')), findsNothing);
    expect(fakeHw.loadState().totalStars, 27);
    expect(fakeLedger.loadState().entries, isEmpty);

    await container.read(parentTestUnlockAllProvider.notifier).setEnabled(false);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('buy_char_bruno')), findsOneWidget);
    expect(fakeHw.loadState().totalStars, 27);
  });

  testWidgets('WordAlbumPage lights up completed lesson cards and flips on tap',
      (tester) async {
    final fakeTokens = _FakeTokenStorage(valid: true);
    final fakeHw = _FakeHomeworkStorage();
    final fakeProgress = _FakeProgressStorage();
    await fakeProgress.saveProgress(
      'L1_01',
      const LessonProgressData(
        currentStep: 5,
        playSeconds: 600,
        completedInteractions: [],
        status: 'completed',
        updatedAt: '2026-12-10T10:00:00Z',
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          tokenStorageProvider.overrideWithValue(fakeTokens),
          apiClientProvider.overrideWithValue(
            _FakeApiClient(tokenStorage: fakeTokens),
          ),
          progressStorageProvider.overrideWithValue(fakeProgress),
          homeworkStorageProvider.overrideWithValue(fakeHw),
          characterStorageProvider.overrideWithValue(_FakeCharacterStorage()),
          starLedgerStorageProvider.overrideWithValue(_FakeStarLedgerStorage()),
          wordAlbumStorageProvider.overrideWithValue(_FakeWordAlbumStorage()),
          dailyQuestsStorageProvider.overrideWithValue(_FakeDailyQuestsStorage()),
        ],
        child: const MaterialApp(home: WordAlbumPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('hello'), findsOneWidget);
    await tester.tap(find.byKey(const Key('album_card_L1_01_hello')));
    await tester.pumpAndSettle();
    expect(find.text('你好'), findsOneWidget);
  });
}
