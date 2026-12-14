import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lingua_adventure_app/core/api/api_client.dart';
import 'package:lingua_adventure_app/core/config/app_settings_service.dart';
import 'package:lingua_adventure_app/core/storage/homework_storage_service.dart';
import 'package:lingua_adventure_app/core/storage/progress_storage_service.dart';
import 'package:lingua_adventure_app/core/storage/secure_storage_service.dart';
import 'package:lingua_adventure_app/core/storage/star_ledger_service.dart';
import 'package:lingua_adventure_app/features/album/word_album_service.dart';
import 'package:lingua_adventure_app/features/character/character_provider.dart';
import 'package:lingua_adventure_app/features/lesson/l1_curriculum_data.dart';
import 'package:lingua_adventure_app/features/lesson/lesson_models.dart';
import 'package:lingua_adventure_app/features/lesson/lesson_player_page.dart';
import 'package:lingua_adventure_app/features/lesson/lesson_unit_content.dart';
import 'package:lingua_adventure_app/features/lesson/lesson_unit_stages.dart';
import 'package:material_ui/material_ui.dart';

class _S7ApiClient extends ApiClient {
  _S7ApiClient()
      : super(
          tokenStorage: _S7TokenStorage(),
          dio: Dio()
            ..interceptors.add(
              InterceptorsWrapper(
                onRequest: (options, handler) => handler.resolve(
                  Response(requestOptions: options, statusCode: 200, data: const <String, dynamic>{}),
                ),
              ),
            ),
        );
}

class _S7TokenStorage implements TokenStorage {
  @override
  Future<void> clearSession() async {}
  @override
  Future<bool> hasValidToken() async => true;
  @override
  Future<String?> readToken() async => 'fake-jwt';
  @override
  Future<void> saveSession({required String token, required int expiresAtEpoch}) async {}
}

class _S7ProgressStorage implements ProgressStorage {
  final Map<String, LessonProgressData> _m = {};
  @override
  LessonProgressData getProgress(String lessonId) => _m[lessonId] ?? LessonProgressData.initial();
  @override
  Future<void> saveProgress(String lessonId, LessonProgressData data) async => _m[lessonId] = data;
}

class _S7HomeworkStorage implements HomeworkStorage {
  HomeworkState _s = HomeworkState.initial();
  @override
  HomeworkState loadState() => _s;
  @override
  Future<void> saveState(HomeworkState state) async => _s = state;
}

class _S7CharacterStorage implements CharacterStorage {
  CharacterId _c = CharacterId.milo;
  @override
  CharacterId loadSelected() => _c;
  @override
  Future<void> saveSelected(CharacterId id) async => _c = id;
}

class _S7StarLedgerStorage implements StarLedgerStorage {
  StarLedgerState _s = StarLedgerState.initial();
  @override
  StarLedgerState loadState() => _s;
  @override
  Future<void> saveState(StarLedgerState state) async => _s = state;
}

class _S7WordAlbumStorage implements WordAlbumStorage {
  WordAlbumState _s = const WordAlbumState(collectedWords: {}, completedLessonAlbums: {});
  @override
  WordAlbumState loadState() => _s;
  @override
  Future<void> saveState(WordAlbumState state) async => _s = state;
}

void main() {
  test('1. All 12 lessons have distinct songs, 4-scene 8-line stories, 4 talk turns, and non-32s durations', () {
    final songs = <String>{};
    final stories = <String>{};
    for (var i = 1; i <= 12; i++) {
      final id = 'L1_${i.toString().padLeft(2, '0')}';
      final b = LessonUnitCatalog.forLesson(id);
      expect(b.unitDurationsSec.length, 5);
      expect(b.unitDurationsSec.every((d) => d > 60), isTrue);
      expect(b.lyrics.length, 4);
      expect(b.storyScenes.length, 8);
      expect(b.storyScenes.map((s) => s.sceneName).toSet().length, 4);
      expect(b.talkTurns.length, 4);
      expect(b.gameOrderedTokens.length, 4);
      songs.add(b.songTitle);
      stories.add(b.storyTitle);
    }
    expect(songs.length, 12);
    expect(stories.length, 12);
  });

  test('2. Sample lesson L1_01 covers Hello Song, >=2 Hello lines, and listenPick game', () {
    final b = LessonUnitCatalog.forLesson('L1_01');
    expect(b.displayTitle, 'Hello Milo');
    expect(b.songTitle, contains('Hello Song'));
    final helloLines = b.storyScenes.where((s) => s.en.contains('Hello')).length;
    expect(helloLines, greaterThanOrEqualTo(2));
    expect(b.gameKind, LessonGameKind.listenPick);
  });

  test('3. Sample lesson L1_02 covers Milo\'s Morning, Good Morning Song, sun/morning/milk/brush, and dragOrder', () {
    final b = LessonUnitCatalog.forLesson('L1_02');
    expect(b.displayTitle, "Milo's Morning");
    expect(b.songTitle, contains('Good Morning Song'));
    final joined = b.storyScenes.map((s) => s.en.toLowerCase()).join(' ');
    for (final w in ['sun', 'morning', 'milk', 'brush']) {
      expect(RegExp(w).allMatches(joined).length, greaterThanOrEqualTo(2));
    }
    expect(b.gameKind, LessonGameKind.dragOrder);
  });

  test('4. L1_01 to L1_12 rotate across all 6 LessonGameKind variants', () {
    final kinds = <LessonGameKind>{};
    for (var i = 1; i <= 12; i++) {
      kinds.add(LessonUnitCatalog.forLesson('L1_${i.toString().padLeft(2, '0')}').gameKind);
    }
    expect(kinds.length, LessonGameKind.values.length);
  });

  test('5. LessonProgressData requires all 5 units for allFiveUnitsCompleted', () {
    const partial = LessonProgressData(
      currentStep: 4,
      playSeconds: 100,
      completedInteractions: [],
      status: 'in_progress',
      updatedAt: '',
      completedUnits: [1, 2, 3, 4],
    );
    expect(partial.allFiveUnitsCompleted, isFalse);
    final full = partial.copyWith(completedUnits: [1, 2, 3, 4, 5]);
    expect(full.allFiveUnitsCompleted, isTrue);
  });

  testWidgets('6. AdaptiveLessonTitleBanner renders Milo\'s Morning without overflow on narrow 360px width', (tester) async {
    tester.view.physicalSize = const Size(360, 400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: AdaptiveLessonTitleBanner(
            title: "Milo's Morning",
            subtitle: 'Good morning! Let us start our happy English day!',
          ),
        ),
      ),
    );
    expect(find.text("Milo's Morning"), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('7. WarmUpUnitView renders karaoke lyrics and sing-along button', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var completed = false;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          characterStorageProvider.overrideWithValue(_S7CharacterStorage()),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: WarmUpUnitView(
              bundle: LessonUnitCatalog.forLesson('L1_01'),
              isCompleted: false,
              onCompleteUnit: () => completed = true,
            ),
          ),
        ),
      ),
    );
    expect(find.byKey(const Key('unit_stage_warmup')), findsOneWidget);
    expect(find.byKey(const Key('warmup_sing_btn')), findsOneWidget);
    await tester.tap(find.text('完成本单元，进入下一步 ➡'));
    expect(completed, isTrue);
  });

  testWidgets('8. StoryUnitView completes on correct quiz and records wrong answer as 听辨错', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    WrongQuestionItem? recordedWrong;
    var completed = false;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          characterStorageProvider.overrideWithValue(_S7CharacterStorage()),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: StoryUnitView(
              bundle: LessonUnitCatalog.forLesson('L1_01'),
              isCompleted: false,
              onCompleteUnit: () => completed = true,
              onWrongQuiz: (w) => recordedWrong = w,
            ),
          ),
        ),
      ),
    );
    for (var i = 0; i < 8; i++) {
      await tester.tap(find.byKey(const Key('story_next_or_quiz_btn')));
      await tester.pump();
    }
    await tester.tap(find.byKey(const Key('story_quiz_sun')));
    await tester.pump();
    expect(recordedWrong?.category, '听辨错');
    await tester.tap(find.byKey(const Key('story_quiz_milk')));
    await tester.pump();
    expect(completed, isTrue);
  });

  testWidgets('9. WordsUnitView hides phonetics in 6-8 mode and shows phonetics in 9-12 mode', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final container = ProviderContainer(
      overrides: [
        apiClientProvider.overrideWithValue(_S7ApiClient()),
        characterStorageProvider.overrideWithValue(_S7CharacterStorage()),
        progressStorageProvider.overrideWithValue(_S7ProgressStorage()),
        homeworkStorageProvider.overrideWithValue(_S7HomeworkStorage()),
        starLedgerStorageProvider.overrideWithValue(_S7StarLedgerStorage()),
        wordAlbumStorageProvider.overrideWithValue(_S7WordAlbumStorage()),
      ],
    );
    await container.read(appSettingsProvider.notifier).setAgeGroup('6-8', syncCloud: false);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Scaffold(
            body: WordsUnitView(
              bundle: LessonUnitCatalog.forLesson('L1_01'),
              isCompleted: false,
              onCompleteUnit: () {},
              onScoreEarned: (_) {},
            ),
          ),
        ),
      ),
    );
    expect(find.text('/həˈləʊ/'), findsNothing);

    await container.read(appSettingsProvider.notifier).setAgeGroup('9-12', syncCloud: false);
    await tester.pump();
    expect(find.text('/həˈləʊ/'), findsOneWidget);

    await tester.tap(find.byKey(const Key('words_follow_read_btn')));
    await tester.pump();
    expect(find.textContaining('练习鼓励分'), findsOneWidget);
  });

  testWidgets('10. TalkUnitView advances 4 turns on correct choices and hints on wrong choice', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var completed = false;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          characterStorageProvider.overrideWithValue(_S7CharacterStorage()),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: TalkUnitView(
              bundle: LessonUnitCatalog.forLesson('L1_01'),
              isCompleted: false,
              onCompleteUnit: () => completed = true,
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('talk_choice_no')));
    await tester.pump();
    expect(find.textContaining('再试一次哦'), findsOneWidget);

    for (var i = 0; i < 4; i++) {
      await tester.tap(find.byKey(const Key('talk_choice_ok')));
      await tester.pump();
    }
    expect(completed, isTrue);
  });

  testWidgets('11. GameUnitView triggers Combo x3 and completes after 4 tokens', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var completed = false;
    final b = LessonUnitCatalog.forLesson('L1_01');
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          tokenStorageProvider.overrideWithValue(_S7TokenStorage()),
          apiClientProvider.overrideWithValue(_S7ApiClient()),
          characterStorageProvider.overrideWithValue(_S7CharacterStorage()),
          homeworkStorageProvider.overrideWithValue(_S7HomeworkStorage()),
          starLedgerStorageProvider.overrideWithValue(_S7StarLedgerStorage()),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: GameUnitView(
              bundle: b,
              isCompleted: false,
              onCompleteUnit: () => completed = true,
              onWrongGame: (_) {},
            ),
          ),
        ),
      ),
    );
    for (var i = 0; i < b.gameOrderedTokens.length; i++) {
      await tester.tap(find.byKey(Key('game_token_${b.gameOrderedTokens[i].token}')));
      await tester.pump();
      if (i == 2) {
        expect(find.textContaining('Combo x3'), findsOneWidget);
      }
    }
    expect(completed, isTrue);
    await tester.pumpAndSettle();
  });

  testWidgets('12. LessonPlayerShell switches across all 5 distinct unit views', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final c = L1Curriculum.forLesson('L1_01');
    final detail = LessonDetail(
      schemaVersion: '1.0',
      id: 'L1_01',
      level: 'L1',
      title: 'Hello Milo',
      videoUrl: '',
      lessonType: 'standard_25m',
      duration: 1500,
      vocabList: [
        for (final w in c.words) VocabItem(vocabId: 'V_${w.word}', word: w.word, meaningZh: w.zh),
      ],
      steps: const [
        LessonStep(stepIndex: 1, stepId: 'S1', type: 'warmup_video', title: '1. 热身歌曲', duration: 90, resourceUrl: '', subtitleVtt: '', allowSpeed: [0.75, 1.0, 1.25], interactions: []),
        LessonStep(stepIndex: 2, stepId: 'S2', type: 'story_video_overlay', title: '2. 情景故事', duration: 140, resourceUrl: '', subtitleVtt: '', allowSpeed: [0.75, 1.0, 1.25], interactions: []),
        LessonStep(stepIndex: 3, stepId: 'S3', type: 'vocab_drill', title: '3. 单词学习', duration: 210, resourceUrl: '', subtitleVtt: '', allowSpeed: [0.75, 1.0, 1.25], interactions: []),
        LessonStep(stepIndex: 4, stepId: 'S4', type: 'ai_dialogue_slot', title: '4. 情景对话', duration: 150, resourceUrl: '', subtitleVtt: '', allowSpeed: [0.75, 1.0, 1.25], interactions: []),
        LessonStep(stepIndex: 5, stepId: 'S5', type: 'wrap_up_game', title: '5. 趣味游戏', duration: 150, resourceUrl: '', subtitleVtt: '', allowSpeed: [0.75, 1.0, 1.25], interactions: []),
      ],
      progress: LessonProgressData.initial(),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          tokenStorageProvider.overrideWithValue(_S7TokenStorage()),
          apiClientProvider.overrideWithValue(_S7ApiClient()),
          progressStorageProvider.overrideWithValue(_S7ProgressStorage()),
          homeworkStorageProvider.overrideWithValue(_S7HomeworkStorage()),
          starLedgerStorageProvider.overrideWithValue(_S7StarLedgerStorage()),
          wordAlbumStorageProvider.overrideWithValue(_S7WordAlbumStorage()),
          characterStorageProvider.overrideWithValue(_S7CharacterStorage()),
        ],
        child: MaterialApp(home: Scaffold(body: LessonPlayerShell(lesson: detail))),
      ),
    );
    await tester.pump();
    expect(find.byKey(const Key('unit_stage_warmup')), findsOneWidget);

    await tester.tap(find.byKey(const Key('step_tab_2')));
    await tester.pump();
    expect(find.byKey(const Key('unit_stage_story')), findsOneWidget);

    await tester.tap(find.byKey(const Key('step_tab_3')));
    await tester.pump();
    expect(find.byKey(const Key('unit_stage_words')), findsOneWidget);

    await tester.tap(find.byKey(const Key('step_tab_4')));
    await tester.pump();
    expect(find.byKey(const Key('unit_stage_talk')), findsOneWidget);

    await tester.tap(find.byKey(const Key('step_tab_5')));
    await tester.pump();
    expect(find.byKey(const Key('unit_stage_game')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });
}
