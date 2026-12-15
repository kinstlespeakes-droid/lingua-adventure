import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lingua_adventure_app/core/audio/speech_input_service.dart';
import 'package:lingua_adventure_app/core/storage/secure_storage_service.dart';
import 'package:lingua_adventure_app/core/storage/star_ledger_service.dart';
import 'package:lingua_adventure_app/features/character/character_provider.dart';
import 'package:lingua_adventure_app/features/dialogue/dialogue_page.dart';
import 'package:lingua_adventure_app/features/dialogue/dialogue_storage_service.dart';
import 'package:lingua_adventure_app/features/lesson/lesson_audio_guide.dart';
import 'package:lingua_adventure_app/features/lesson/lesson_unit_stages.dart';
import 'package:lingua_adventure_app/shared/widgets/hold_to_speak_button.dart';
import 'package:material_ui/material_ui.dart';

class _FakeSpeechDriver implements SpeechInputDriver {
  _FakeSpeechDriver({
    this.grantMic = true,
    this.resultTranscript = '',
    this.replayUrl = '',
  });

  final bool grantMic;
  final String resultTranscript;
  final String replayUrl;
  bool replayed = false;

  @override
  Future<bool> startRecording() async => grantMic;

  @override
  Future<SpeechCaptureResult> stopRecording({required int elapsedMs}) async {
    if (!grantMic) {
      return SpeechCaptureResult(
        transcript: '',
        audioBase64: '',
        replayUrl: '',
        durationMs: elapsedMs,
        error: SpeechCaptureError.permissionDenied,
      );
    }
    if (elapsedMs < 500) {
      return SpeechCaptureResult(
        transcript: '',
        audioBase64: '',
        replayUrl: '',
        durationMs: elapsedMs,
        error: SpeechCaptureError.tooShort,
      );
    }
    return SpeechCaptureResult(
      transcript: resultTranscript,
      audioBase64: '',
      replayUrl: replayUrl,
      durationMs: elapsedMs,
      error: resultTranscript.isNotEmpty
          ? SpeechCaptureError.none
          : SpeechCaptureError.emptyResult,
    );
  }

  @override
  void replay(String replayUrl) {
    replayed = true;
  }
}

class _MemoryDialogueStorage implements DialogueStorage {
  final Map<String, List<DialogueMessage>> _store = {};

  @override
  List<DialogueMessage> loadHistory(String characterId) =>
      _store[characterId] ?? const [];

  @override
  Future<void> saveHistory(
    String characterId,
    List<DialogueMessage> messages,
  ) async {
    _store[characterId] = messages;
  }
}

class _MemoryCharacterStorage implements CharacterStorage {
  CharacterId _selected = CharacterId.milo;

  @override
  CharacterId loadSelected() => _selected;

  @override
  Future<void> saveSelected(CharacterId id) async => _selected = id;
}

class _MemoryTokenStorage implements TokenStorage {
  @override
  Future<void> clearSession() async {}

  @override
  Future<String?> readToken() async => null;

  @override
  Future<bool> hasValidToken() async => true;

  @override
  Future<void> saveSession({
    required String token,
    required int expiresAtEpoch,
  }) async {}
}

class _MemoryStarLedgerStorage implements StarLedgerStorage {
  StarLedgerState _state = const StarLedgerState(
    entries: [],
    unlockedItems: [],
    crownBadges: 0,
    sevenDayBadges: 0,
  );

  @override
  StarLedgerState loadState() => _state;

  @override
  Future<void> saveState(StarLedgerState state) async => _state = state;
}

void main() {
  test('1. Audio coverage is 100% across all 12 lessons with 12 distinct melodies', () {
    final report = LessonAudioCoverageVerifier.verifyAll12Lessons();
    expect(report.isComplete, isTrue);
    expect(report.missingItems, isEmpty);
    expect(report.coverageRatio, 1.0);
    expect(report.distinctMelodies, 12);
    expect(report.totalItems, greaterThanOrEqualTo(300));
  });

  test('2. LessonAudioGuideController auto-starts and advances line-by-line', () async {
    final spoken = <String>[];
    final callbacks = <VoidCallback>[];
    final guide = LessonAudioGuideController(
      speakFn: (text, {required characterId, required rate, required onEnded}) {
        spoken.add('$characterId:$text');
        callbacks.add(onEnded);
      },
      stopFn: () {},
    );
    addTearDown(guide.dispose);

    guide.loadSequence(
      const [
        AudioGuideItem(text: 'Line 1', characterId: 'milo', pauseAfter: Duration(milliseconds: 20)),
        AudioGuideItem(text: 'Line 2', characterId: 'luna', pauseAfter: Duration(milliseconds: 20)),
      ],
      initialDelay: const Duration(milliseconds: 20),
    );

    await Future<void>.delayed(const Duration(milliseconds: 60));
    expect(guide.currentIndex, 0);
    expect(spoken.length, 1);
    expect(spoken.first, 'milo:Line 1');

    callbacks.first();
    await Future<void>.delayed(const Duration(milliseconds: 60));
    expect(guide.currentIndex, 1);
    expect(spoken.length, 2);
    expect(spoken.last, 'luna:Line 2');
  });

  test('3. LessonAudioGuideController applies age speed (0.85x vs 1.0x) and user speed', () {
    final rates = <double>[];
    final guide = LessonAudioGuideController(
      speakFn: (text, {required characterId, required rate, required onEnded}) {
        rates.add(rate);
      },
      stopFn: () {},
    );
    addTearDown(guide.dispose);

    guide.configureSpeed(isYounger: true, userSpeed: 1.0);
    expect(guide.effectiveRate, closeTo(0.85, 0.001));

    guide.configureSpeed(isYounger: false, userSpeed: 1.0);
    expect(guide.effectiveRate, closeTo(1.0, 0.001));

    guide.loadSequence(
      const [AudioGuideItem(text: 'sun', characterId: 'milo')],
      initialDelay: Duration.zero,
    );
    guide.startOrResume();
    guide.setUserSpeed(1.25);
    expect(rates.last, closeTo(1.25, 0.001));
  });

  test('4. LessonAudioGuideController.stop() immediately halts old audio on unit switch', () async {
    var stoppedCount = 0;
    final guide = LessonAudioGuideController(
      speakFn: (text, {required characterId, required rate, required onEnded}) {},
      stopFn: () => stoppedCount++,
    );
    addTearDown(guide.dispose);

    guide.loadSequence(
      const [AudioGuideItem(text: 'Line 1', characterId: 'milo')],
      initialDelay: const Duration(milliseconds: 10),
    );
    await Future<void>.delayed(const Duration(milliseconds: 30));
    guide.stop();
    expect(guide.isPlaying, isFalse);
    expect(stoppedCount, greaterThanOrEqualTo(2));
  });

  test('5. LessonAudioGuideController.pauseForRecording() pauses teacher voice', () async {
    var stopCalls = 0;
    final guide = LessonAudioGuideController(
      speakFn: (text, {required characterId, required rate, required onEnded}) {},
      stopFn: () => stopCalls++,
    );
    addTearDown(guide.dispose);

    guide.loadSequence(
      const [AudioGuideItem(text: 'Hello', characterId: 'milo')],
      initialDelay: Duration.zero,
    );
    guide.startOrResume();
    expect(guide.isPlaying, isTrue);

    guide.pauseForRecording();
    expect(guide.isPaused, isTrue);
    expect(stopCalls, greaterThanOrEqualTo(2));
  });

  test('6. LessonAudioGuideController supports jumpTo, previous, next, and replayCurrent', () {
    final spoken = <String>[];
    final guide = LessonAudioGuideController(
      speakFn: (text, {required characterId, required rate, required onEnded}) {
        spoken.add(text);
      },
      stopFn: () {},
    );
    addTearDown(guide.dispose);

    guide.loadSequence(
      const [
        AudioGuideItem(text: 'A', characterId: 'milo'),
        AudioGuideItem(text: 'B', characterId: 'milo'),
        AudioGuideItem(text: 'C', characterId: 'milo'),
      ],
      autoStart: false,
    );
    guide.jumpTo(1);
    expect(guide.currentIndex, 1);
    guide.next();
    expect(guide.currentIndex, 2);
    guide.previous();
    expect(guide.currentIndex, 1);
    guide.replayCurrent();
    expect(spoken, ['B', 'C', 'B', 'B']);
  });

  test('7. LessonAudioGuideController repeatTwice speaks word twice then example sentence', () async {
    final spoken = <String>[];
    final guide = LessonAudioGuideController(
      speakFn: (text, {required characterId, required rate, required onEnded}) {
        spoken.add(text);
        onEnded();
      },
      stopFn: () {},
    );
    addTearDown(guide.dispose);

    guide.loadSequence(
      const [
        AudioGuideItem(
          text: 'sun',
          characterId: 'milo',
          repeatTwice: true,
          secondaryText: 'The sun is warm.',
          pauseAfter: Duration(milliseconds: 10),
        ),
      ],
      initialDelay: Duration.zero,
    );
    guide.startOrResume();
    await Future<void>.delayed(const Duration(milliseconds: 800));
    expect(spoken, ['sun', 'sun', 'The sun is warm.']);
  });

  testWidgets('8. HoldToSpeakButton blocks recording when parental privacy consent is false', (tester) async {
    String? recognized;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HoldToSpeakButton(
            canRecordAudio: false,
            onBeforeRecord: () {},
            onRecognized: (t) => recognized = t,
            driver: _FakeSpeechDriver(resultTranscript: 'What is sun?'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('按住说话'));
    await tester.pumpAndSettle();
    expect(recognized, isNull);
    expect(find.textContaining('家长授权'), findsOneWidget);
  });

  testWidgets('9. HoldToSpeakButton shows friendly Chinese prompt when mic permission is denied', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HoldToSpeakButton(
            canRecordAudio: true,
            onBeforeRecord: () {},
            onRecognized: (_) {},
            driver: _FakeSpeechDriver(grantMic: false),
          ),
        ),
      ),
    );

    await tester.tap(find.text('按住说话'));
    await tester.pumpAndSettle();
    expect(find.textContaining('未检测到麦克风或权限未开启'), findsOneWidget);
  });

  testWidgets('10. HoldToSpeakButton rejects holds shorter than 0.5s', (tester) async {
    String? recognized;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HoldToSpeakButton(
            canRecordAudio: true,
            onBeforeRecord: () {},
            onRecognized: (t) => recognized = t,
            driver: _FakeSpeechDriver(resultTranscript: 'What is sun?'),
          ),
        ),
      ),
    );

    final gesture = await tester.startGesture(tester.getCenter(find.text('按住说话')));
    await tester.pump(const Duration(milliseconds: 150));
    await gesture.up();
    await tester.pumpAndSettle();

    expect(recognized, isNull);
    expect(find.text('太短啦，按住大声说'), findsOneWidget);
  });

  testWidgets('11. HoldToSpeakButton fills recognized text via onRecognized without auto-sending', (tester) async {
    String? recognized;
    var pausedBefore = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HoldToSpeakButton(
            canRecordAudio: true,
            onBeforeRecord: () => pausedBefore = true,
            onRecognized: (t) => recognized = t,
            driver: _FakeSpeechDriver(resultTranscript: 'Hello, Milo!'),
          ),
        ),
      ),
    );

    final gesture = await tester.startGesture(tester.getCenter(find.text('按住说话')));
    await tester.pump(const Duration(milliseconds: 650));
    await gesture.up();
    await tester.pumpAndSettle();

    expect(pausedBefore, isTrue);
    expect(recognized, 'Hello, Milo!');
    expect(find.textContaining('已识别'), findsOneWidget);
  });

  testWidgets('12. HoldToSpeakButton shows retry + replay when recognition is empty and never sends', (tester) async {
    String? recognized;
    final driver = _FakeSpeechDriver(resultTranscript: '', replayUrl: 'blob://test-audio');
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HoldToSpeakButton(
            canRecordAudio: true,
            onBeforeRecord: () {},
            onRecognized: (t) => recognized = t,
            driver: driver,
          ),
        ),
      ),
    );

    final gesture = await tester.startGesture(tester.getCenter(find.text('按住说话')));
    await tester.pump(const Duration(milliseconds: 650));
    await gesture.up();
    await tester.pumpAndSettle();

    expect(recognized, isNull);
    expect(find.text('没听清，再说一次吧'), findsOneWidget);
    expect(find.byKey(const Key('hold_to_speak_replay')), findsOneWidget);
    await tester.tap(find.byKey(const Key('hold_to_speak_replay')));
    expect(driver.replayed, isTrue);
  });

  testWidgets('13. UnitUnifiedControlBar enforces >=64dp buttons for 6-8 and >=56dp for 9-12', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: UnitUnifiedControlBar(
            isYounger: true,
            isPlaying: false,
            playbackSpeed: 1.0,
            showSubtitles: true,
            bgmMuted: false,
            onPlayPause: () {},
            onPrev: () {},
            onNext: () {},
            onReplay: () {},
            onSpeedChanged: (_) {},
            onToggleSubtitles: () {},
            onToggleBgm: () {},
          ),
        ),
      ),
    );

    final boxYounger = tester.getSize(find.byKey(const Key('unit_ctrl_play_pause')));
    expect(boxYounger.height, greaterThanOrEqualTo(64.0));
    expect(find.byKey(const Key('bgm_toggle_button')), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: UnitUnifiedControlBar(
            isYounger: false,
            isPlaying: true,
            playbackSpeed: 1.0,
            showSubtitles: true,
            bgmMuted: false,
            onPlayPause: () {},
            onPrev: () {},
            onNext: () {},
            onReplay: () {},
            onSpeedChanged: (_) {},
            onToggleSubtitles: () {},
            onToggleBgm: () {},
          ),
        ),
      ),
    );
    final boxOlder = tester.getSize(find.byKey(const Key('unit_ctrl_play_pause')));
    expect(boxOlder.height, greaterThanOrEqualTo(56.0));
  });

  testWidgets('14. DialoguePage mounts shared HoldToSpeakButton with dialogue_mic_hold key', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          tokenStorageProvider.overrideWithValue(_MemoryTokenStorage()),
          characterStorageProvider.overrideWithValue(_MemoryCharacterStorage()),
          dialogueStorageProvider.overrideWithValue(_MemoryDialogueStorage()),
          starLedgerStorageProvider.overrideWithValue(_MemoryStarLedgerStorage()),
        ],
        child: const MaterialApp(home: DialoguePage(lessonId: 'L1_02')),
      ),
    );
    await tester.pump();
    expect(find.byKey(const Key('dialogue_mic_hold')), findsOneWidget);
    expect(find.byKey(const Key('dialogue_text_input')), findsOneWidget);
  });
}
