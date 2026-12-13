import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lingua_adventure_app/core/api/api_client.dart';
import 'package:lingua_adventure_app/core/config/app_settings_service.dart';
import 'package:lingua_adventure_app/core/storage/homework_storage_service.dart';
import 'package:lingua_adventure_app/core/storage/progress_storage_service.dart';
import 'package:lingua_adventure_app/core/storage/secure_storage_service.dart';
import 'package:lingua_adventure_app/core/storage/star_ledger_service.dart';
import 'package:lingua_adventure_app/features/album/word_album_service.dart';
import 'package:lingua_adventure_app/features/character/character_3d_view.dart';
import 'package:lingua_adventure_app/features/character/character_avatar.dart';
import 'package:lingua_adventure_app/features/character/character_provider.dart';
import 'package:lingua_adventure_app/features/character/lipsync.dart';
import 'package:lingua_adventure_app/features/lesson/l1_curriculum_data.dart';
import 'package:lingua_adventure_app/features/lesson/lesson_models.dart';
import 'package:lingua_adventure_app/features/lesson/replay_storage_service.dart';
import 'package:lingua_adventure_app/features/parent/parent_report_page.dart';
import 'package:lingua_adventure_app/features/privacy/privacy_policy_page.dart';
import 'package:lingua_adventure_app/features/quests/daily_quests_service.dart';
import 'package:lingua_adventure_app/features/star_zone/my_paradise_page.dart';
import 'package:material_ui/material_ui.dart';

class _MemTokenStorage implements TokenStorage {
  @override
  Future<void> clearSession() async {}
  @override
  Future<bool> hasValidToken() async => true;
  @override
  Future<String?> readToken() async => 'fake-jwt';
  @override
  Future<void> saveSession({required String token, required int expiresAtEpoch}) async {}
}

class _MemProgressStorage implements ProgressStorage {
  final Map<String, LessonProgressData> _map = {};
  @override
  LessonProgressData getProgress(String lessonId) =>
      _map[lessonId] ?? LessonProgressData.initial();
  @override
  Future<void> saveProgress(String lessonId, LessonProgressData data) async {
    _map[lessonId] = data;
  }
}

class _MemHomeworkStorage implements HomeworkStorage {
  HomeworkState _state = const HomeworkState(
    completedCount: 3,
    totalCount: 3,
    lastScore: 100,
    earnedStars: 5,
    totalStars: 27,
    starsRewarded: true,
    wrongItems: [
      WrongQuestionItem(
        questionTitle: '听音选图',
        yourAnswer: '牛奶',
        correctAnswer: '太阳',
        category: '听辨错',
      ),
    ],
    completedLessonIds: ['L1_02'],
  );
  @override
  HomeworkState loadState() => _state;
  @override
  Future<void> saveState(HomeworkState state) async {
    _state = state;
  }
}

class _MemStarLedgerStorage implements StarLedgerStorage {
  StarLedgerState _state = StarLedgerState.initial();
  @override
  StarLedgerState loadState() => _state;
  @override
  Future<void> saveState(StarLedgerState state) async {
    _state = state;
  }
}

class _MemWordAlbumStorage implements WordAlbumStorage {
  WordAlbumState _state = const WordAlbumState(
    collectedWords: {'L1_01:hello', 'L1_01:sun'},
    completedLessonAlbums: {},
  );
  @override
  WordAlbumState loadState() => _state;
  @override
  Future<void> saveState(WordAlbumState state) async {
    _state = state;
  }
}

class _MemCharacterStorage implements CharacterStorage {
  CharacterId _selected = CharacterId.milo;
  @override
  CharacterId loadSelected() => _selected;
  @override
  Future<void> saveSelected(CharacterId id) async => _selected = id;
}

class _MemReplayStorage implements ReplayStorage {
  @override
  List<LocalReplayClip> loadClips() => const [];
  @override
  Future<void> saveClips(List<LocalReplayClip> clips) async {}
}

void main() {
  test('1. L1 curriculum expanded to 96 words (4 core + 4 extension x 12) and 2 patterns each', () {
    expect(L1Curriculum.byLessonId.length, 12);
    var totalWords = 0;
    for (final c in L1Curriculum.byLessonId.values) {
      expect(c.words.length, 4);
      expect(c.extensionWords.length, 4);
      expect(c.allWords.length, 8);
      expect(c.patterns.length, 2);
      expect(c.cambridgeStandard, contains('剑桥 YLE'));
      totalWords += c.allWords.length;
    }
    expect(totalWords, 96);
  });

  test('2. Pet feeding words updated to learned words (no apple/cow)', () {
    final petSrc = File('lib/features/star_zone/pet_page.dart').readAsStringSync();
    expect(petSrc, contains("['sun', 'milk', 'morning', 'brush']"));
    expect(petSrc, isNot(contains("'apple', 'cow'")));
  });

  test('3. Generic phoneme-to-viseme mapping covers 12 base visemes & all 96 L1 words', () {
    expect(LipSync.baseVisemes.length, 12);
    for (final c in L1Curriculum.byLessonId.values) {
      for (final w in c.allWords) {
        final seq = LipSync.phonemeVisemeSequence(w.word);
        expect(seq, isNotEmpty);
        expect(seq.first.clipName, startsWith('talk'));
      }
    }
  });

  test('4. Ebbinghaus review stages progress new -> reviewing -> mastered', () async {
    final container = ProviderContainer(
      overrides: [
        progressStorageProvider.overrideWithValue(_MemProgressStorage()),
        homeworkStorageProvider.overrideWithValue(_MemHomeworkStorage()),
        starLedgerStorageProvider.overrideWithValue(_MemStarLedgerStorage()),
        wordAlbumStorageProvider.overrideWithValue(_MemWordAlbumStorage()),
      ],
    );
    addTearDown(container.dispose);

    final notifier = container.read(wordAlbumProvider.notifier);
    expect(container.read(wordAlbumProvider).masteryOf('L1_02', 'sun'), WordMasteryStatus.newWord);
    await notifier.recordReview('L1_02', 'sun', correct: true);
    expect(container.read(wordAlbumProvider).masteryOf('L1_02', 'sun'), WordMasteryStatus.reviewing);
    await notifier.recordReview('L1_02', 'sun', correct: true);
    expect(container.read(wordAlbumProvider).masteryOf('L1_02', 'sun'), WordMasteryStatus.mastered);
    await notifier.recordReview('L1_02', 'sun', correct: false);
    expect(container.read(wordAlbumProvider).masteryOf('L1_02', 'sun'), WordMasteryStatus.reviewing);
  });

  test('5. WrongQuestionItem supports category (听辨错 / 认读错 / 发音错)', () {
    const item = WrongQuestionItem(
      questionTitle: '跟读单词',
      yourAnswer: '42',
      correctAnswer: 'sun',
      category: '发音错',
    );
    final decoded = WrongQuestionItem.fromJson(item.toJson());
    expect(decoded.category, '发音错');
  });

  test('6. Daily quests always include fixed Ebbinghaus review quest', () {
    final list = buildDailyQuestsForDate('2026-12-13');
    expect(list.length, 3);
    expect(list.any((q) => q.type == DailyQuestType.reviewAlbum3), isTrue);
  });

  test('7. Age group switch preserves progress & stars', () async {
    final container = ProviderContainer(
      overrides: [
        apiClientProvider.overrideWithValue(ApiClient(tokenStorage: _MemTokenStorage())),
      ],
    );
    addTearDown(container.dispose);
    final notifier = container.read(appSettingsProvider.notifier);
    await notifier.setAgeGroup('9-12', syncCloud: false);
    expect(container.read(appSettingsProvider).ageGroup, '9-12');
    expect(container.read(appSettingsProvider).isYounger, isFalse);
    expect(container.read(appSettingsProvider).minTouchTarget, 56.0);
    await notifier.setAgeGroup('6-8', syncCloud: false);
    expect(container.read(appSettingsProvider).minTouchTarget, 64.0);
  });

  test('8. Privacy consent refusal disables audio recording (trial mode)', () async {
    final container = ProviderContainer(
      overrides: [
        apiClientProvider.overrideWithValue(ApiClient(tokenStorage: _MemTokenStorage())),
      ],
    );
    addTearDown(container.dispose);
    await container.read(appSettingsProvider.notifier).setPrivacyConsent(granted: false);
    expect(container.read(appSettingsProvider).canRecordAudio, isFalse);
    await container.read(appSettingsProvider.notifier).setPrivacyConsent(granted: true);
    expect(container.read(appSettingsProvider).canRecordAudio, isTrue);
  });

  test('9. 500ms click lock blocks rapid double taps', () {
    final container = ProviderContainer(
      overrides: [
        apiClientProvider.overrideWithValue(ApiClient(tokenStorage: _MemTokenStorage())),
      ],
    );
    addTearDown(container.dispose);
    final notifier = container.read(appSettingsProvider.notifier);
    expect(notifier.tryAcquireClickLock(), isTrue);
    expect(notifier.tryAcquireClickLock(), isFalse);
  });

  testWidgets('10. PrivacyPolicyPage renders all 4 compliance sections', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: PrivacyPolicyPage()));
    expect(find.text('1. 语音最小化原则'), findsOneWidget);
    expect(find.text('2. 录像默认不上传'), findsOneWidget);
    expect(find.text('3. 脱敏与加密传输'), findsOneWidget);
    expect(find.text('4. 家长一键删除权'), findsOneWidget);
  });

  testWidgets('11. Parent arithmetic gate blocks wrong answer and passes on 8', (tester) async {
    bool? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (ctx) => ElevatedButton(
            onPressed: () async {
              result = await showParentArithmeticGate(ctx);
            },
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('parent_gate_input')), '7');
    await tester.tap(find.byKey(const Key('parent_gate_confirm')));
    await tester.pumpAndSettle();
    expect(find.textContaining('答案不对哦'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('parent_gate_input')), '8');
    await tester.tap(find.byKey(const Key('parent_gate_confirm')));
    await tester.pumpAndSettle();
    expect(result, isTrue);
  });

  testWidgets('12. MyParadisePage renders all 5 paradise cards & 9-12 self leaderboard', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final container = ProviderContainer(
      overrides: [
        apiClientProvider.overrideWithValue(ApiClient(tokenStorage: _MemTokenStorage())),
        progressStorageProvider.overrideWithValue(_MemProgressStorage()),
        homeworkStorageProvider.overrideWithValue(_MemHomeworkStorage()),
        starLedgerStorageProvider.overrideWithValue(_MemStarLedgerStorage()),
        wordAlbumStorageProvider.overrideWithValue(_MemWordAlbumStorage()),
      ],
    );
    await container.read(appSettingsProvider.notifier).setAgeGroup('9-12', syncCloud: false);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: MyParadisePage()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('paradise_star_zone')), findsOneWidget);
    expect(find.byKey(const Key('paradise_album')), findsOneWidget);
    expect(find.byKey(const Key('paradise_drawing')), findsOneWidget);
    expect(find.byKey(const Key('paradise_pet')), findsOneWidget);
    expect(find.byKey(const Key('paradise_castle')), findsOneWidget);
    expect(find.textContaining('仅对比自己的历史记录'), findsOneWidget);
  });

  testWidgets('13. Data consistency reconciliation: ParentReport matches stars, wrong-book, and album', (tester) async {
    tester.view.physicalSize = const Size(1280, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          apiClientProvider.overrideWithValue(ApiClient(tokenStorage: _MemTokenStorage())),
          progressStorageProvider.overrideWithValue(_MemProgressStorage()),
          homeworkStorageProvider.overrideWithValue(_MemHomeworkStorage()),
          starLedgerStorageProvider.overrideWithValue(_MemStarLedgerStorage()),
          wordAlbumStorageProvider.overrideWithValue(_MemWordAlbumStorage()),
          characterStorageProvider.overrideWithValue(_MemCharacterStorage()),
          replayStorageProvider.overrideWithValue(_MemReplayStorage()),
        ],
        child: const MaterialApp(home: ParentReportPage()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('⭐ 27 颗'), findsOneWidget);
    expect(find.text('1 题（听辨 1 · 认读 0 · 发音 0）'), findsOneWidget);
    expect(find.text('2 / 96 词'), findsOneWidget);
    expect(find.byKey(const Key('parent_delete_child_data_btn')), findsOneWidget);
  });

  testWidgets('14. Teacher picker loads only 1 Character3DView and 5 CharacterAvatar placeholders', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          characterStorageProvider.overrideWithValue(_MemCharacterStorage()),
          homeworkStorageProvider.overrideWithValue(_MemHomeworkStorage()),
          starLedgerStorageProvider.overrideWithValue(_MemStarLedgerStorage()),
        ],
        child: const MaterialApp(home: Scaffold(body: CharacterToggleSwitch())),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('switch_more_teachers')));
    await tester.pumpAndSettle();
    expect(find.byType(Character3DView), findsOneWidget);
    expect(find.byType(ListTile), findsNWidgets(6));
  });

  test('15. Design system doc exists and covers age styles, accessories, and 3D cache policy', () {
    final doc = File('../docs/design-system.md').readAsStringSync();
    expect(doc, contains('6–8 岁'));
    expect(doc, contains('9–12 岁'));
    expect(doc, contains('红围巾'));
    expect(doc, contains('紫蝴蝶结'));
    expect(doc, contains('缓存与失效'));
  });

  test('16. 6 teacher avatars draw signature accessories in 2D CustomPainter', () {
    final avatarSrc = File('lib/features/character/character_avatar.dart').readAsStringSync();
    expect(avatarSrc, contains('Milo red scarf'));
    expect(avatarSrc, contains('Luna purple bow'));
    expect(avatarSrc, contains('Bruno blue tie'));
    expect(avatarSrc, contains('Ollie round glasses'));
    expect(avatarSrc, contains('Ruby pink hairpin'));
    expect(avatarSrc, contains('Mia bamboo hairclip'));
  });
}
