import 'dart:async';

import 'package:flutter/foundation.dart';

import 'l1_curriculum_data.dart';
import 'lesson_unit_content.dart';
import 'word_speaker.dart';

class AudioGuideItem {
  const AudioGuideItem({
    required this.text,
    required this.characterId,
    this.repeatTwice = false,
    this.secondaryText,
    this.pauseAfter = const Duration(milliseconds: 800),
  });

  final String text;
  final String characterId;
  final bool repeatTwice;
  final String? secondaryText;
  final Duration pauseAfter;
}

class AudioCoverageReport {
  const AudioCoverageReport({
    required this.totalItems,
    required this.coveredItems,
    required this.missingItems,
    required this.distinctMelodies,
  });

  final int totalItems;
  final int coveredItems;
  final List<String> missingItems;
  final int distinctMelodies;

  double get coverageRatio => totalItems == 0 ? 1.0 : coveredItems / totalItems;
  bool get isComplete => missingItems.isEmpty && totalItems > 0;
}

class LessonAudioCoverageVerifier {
  LessonAudioCoverageVerifier._();

  static const Map<String, String> lessonMelodies = {
    'L1_01': 'C大调进行曲 (380ms/拍 · Hello Song)',
    'L1_02': 'D大调晨光上行 (340ms/拍 · Good Morning)',
    'L1_03': 'G大调农场跳音 (320ms/拍 · Farm Bounce)',
    'L1_04': 'F大调彩虹音阶 (360ms/拍 · Rainbow)',
    'L1_05': 'C大调分解和弦 (300ms/拍 · 1-2-3-4 Jump)',
    'L1_06': '三拍子家庭圆舞曲 (420ms/拍 · Family Waltz)',
    'L1_07': 'E大调果园轻快曲 (330ms/拍 · Fruit Garden)',
    'L1_08': 'F/Dm课堂律动 (350ms/拍 · Classroom)',
    'L1_09': 'B小调微风变奏 (390ms/拍 · Weather Fun)',
    'L1_10': 'G大调高音玩具舞 (290ms/拍 · Toy Box)',
    'L1_11': 'C大调跳跃节拍 (310ms/拍 · Move Body)',
    'L1_12': '慢板晚安摇篮曲 (480ms/拍 · Twinkle Star)',
  };

  static AudioCoverageReport verifyAll12Lessons() {
    var total = 0;
    var covered = 0;
    final missing = <String>[];

    for (var i = 1; i <= 12; i++) {
      final id = 'L1_${i.toString().padLeft(2, '0')}';
      final bundle = LessonUnitCatalog.forLesson(id);

      void check(String label, String value) {
        total++;
        if (value.trim().isNotEmpty) {
          covered++;
        } else {
          missing.add('$id:$label');
        }
      }

      for (var j = 0; j < bundle.lyrics.length; j++) {
        check('warmup_$j', bundle.lyrics[j].en);
      }
      for (var j = 0; j < bundle.storyScenes.length; j++) {
        check('story_$j', bundle.storyScenes[j].en);
      }
      check('story_quiz', bundle.storyQuiz.promptZh);
      final words = L1Curriculum.forLesson(id).allWords;
      for (var j = 0; j < words.length; j++) {
        final w = words[j];
        check('word_${j}_${w.word}', w.word);
        final ex = bundle.wordMeta[w.word.toLowerCase()]?.exampleEn ?? w.word;
        check('word_ex_$j', ex);
      }
      for (var j = 0; j < bundle.talkTurns.length; j++) {
        check('talk_$j', bundle.talkTurns[j].teacherEn);
      }
      check('game_rule', bundle.gameRuleZh);
    }

    return AudioCoverageReport(
      totalItems: total,
      coveredItems: covered,
      missingItems: missing,
      distinctMelodies: lessonMelodies.length,
    );
  }
}

typedef AudioSpeakFn = void Function(
  String text, {
  required String characterId,
  required double rate,
  required VoidCallback onEnded,
});

/// Reusable auto-guided audio sequencer for all 5 units (Sprint 8).
class LessonAudioGuideController extends ChangeNotifier {
  LessonAudioGuideController({
    AudioSpeakFn? speakFn,
    VoidCallback? stopFn,
  })  : _speakFn = speakFn ?? _defaultSpeak,
        _stopFn = stopFn ?? WordSpeaker.stop;

  final AudioSpeakFn _speakFn;
  final VoidCallback _stopFn;

  List<AudioGuideItem> _items = const [];
  int _currentIndex = 0;
  bool _isPlaying = false;
  bool _isPaused = false;
  bool _completed = false;
  bool _awaitingUserTap = false;
  double _ageBaseRate = 0.85;
  double _userSpeed = 1.0;
  int _runToken = 0;
  Timer? _timer;
  VoidCallback? _onSequenceComplete;

  int get currentIndex => _currentIndex;
  bool get isPlaying => _isPlaying;
  bool get isPaused => _isPaused;
  bool get completed => _completed;
  bool get awaitingUserTap => _awaitingUserTap;
  double get ageBaseRate => _ageBaseRate;
  double get userSpeed => _userSpeed;
  double get effectiveRate => (_ageBaseRate * _userSpeed).clamp(0.6, 1.5);
  int get itemCount => _items.length;

  static void _defaultSpeak(
    String text, {
    required String characterId,
    required double rate,
    required VoidCallback onEnded,
  }) {
    WordSpeaker.speak(
      text,
      characterId: characterId,
      rate: rate,
      onEnded: onEnded,
    );
  }

  void configureSpeed({required bool isYounger, double? userSpeed}) {
    _ageBaseRate = isYounger ? 0.85 : 1.0;
    if (userSpeed != null) {
      _userSpeed = userSpeed;
    }
    notifyListeners();
  }

  void setUserSpeed(double speed) {
    _userSpeed = speed;
    notifyListeners();
    if (_isPlaying && !_isPaused && _items.isNotEmpty) {
      // Immediately apply updated speed to current item.
      _playCurrent();
    }
  }

  void loadSequence(
    List<AudioGuideItem> items, {
    bool autoStart = true,
    Duration initialDelay = const Duration(milliseconds: 350),
    VoidCallback? onComplete,
  }) {
    stop();
    _items = items;
    _currentIndex = 0;
    _completed = false;
    _onSequenceComplete = onComplete;
    if (items.isEmpty) {
      notifyListeners();
      return;
    }
    if (!autoStart) {
      _awaitingUserTap = true;
      notifyListeners();
      return;
    }
    _awaitingUserTap = false;
    _isPlaying = true;
    _isPaused = false;
    notifyListeners();
    final token = ++_runToken;
    _timer = Timer(initialDelay, () {
      if (token == _runToken && _isPlaying && !_isPaused) {
        _playCurrent();
      }
    });
  }

  void startOrResume() {
    if (_items.isEmpty) return;
    _awaitingUserTap = false;
    _isPlaying = true;
    _isPaused = false;
    _completed = false;
    notifyListeners();
    _playCurrent();
  }

  void pause() {
    if (!_isPlaying || _isPaused) return;
    _isPaused = true;
    _runToken++;
    _timer?.cancel();
    _stopFn();
    notifyListeners();
  }

  void pauseForRecording() {
    _runToken++;
    _timer?.cancel();
    _stopFn();
    if (_isPlaying && !_isPaused) {
      _isPaused = true;
      notifyListeners();
    }
  }

  void togglePlayPause() {
    if (_awaitingUserTap || _completed || !_isPlaying) {
      if (_completed) _currentIndex = 0;
      startOrResume();
    } else if (_isPaused) {
      startOrResume();
    } else {
      pause();
    }
  }

  void jumpTo(int index, {bool autoPlay = true}) {
    if (_items.isEmpty) return;
    _currentIndex = index.clamp(0, _items.length - 1);
    _completed = false;
    _awaitingUserTap = false;
    if (autoPlay) {
      _isPlaying = true;
      _isPaused = false;
      notifyListeners();
      _playCurrent();
    } else {
      notifyListeners();
    }
  }

  void previous() {
    if (_items.isEmpty) return;
    jumpTo((_currentIndex - 1).clamp(0, _items.length - 1));
  }

  void next() {
    if (_items.isEmpty) return;
    if (_currentIndex + 1 >= _items.length) {
      _finishSequence();
    } else {
      jumpTo(_currentIndex + 1);
    }
  }

  void replayCurrent() {
    if (_items.isEmpty) return;
    _awaitingUserTap = false;
    _isPlaying = true;
    _isPaused = false;
    notifyListeners();
    _playCurrent();
  }

  void stop() {
    _runToken++;
    _timer?.cancel();
    _timer = null;
    _stopFn();
    _isPlaying = false;
    _isPaused = false;
    _awaitingUserTap = false;
    notifyListeners();
  }

  void _playCurrent() {
    if (_items.isEmpty || _currentIndex < 0 || _currentIndex >= _items.length) {
      return;
    }
    final token = ++_runToken;
    _timer?.cancel();
    final item = _items[_currentIndex];

    void afterPrimary() {
      if (token != _runToken || !_isPlaying || _isPaused) return;
      if (item.secondaryText != null && item.secondaryText!.trim().isNotEmpty) {
        _timer = Timer(const Duration(milliseconds: 350), () {
          if (token != _runToken || !_isPlaying || _isPaused) return;
          _speakFn(
            item.secondaryText!,
            characterId: item.characterId,
            rate: effectiveRate,
            onEnded: () => _scheduleAdvance(token, item.pauseAfter),
          );
        });
      } else {
        _scheduleAdvance(token, item.pauseAfter);
      }
    }

    if (item.repeatTwice) {
      // First pass slower (0.75x) then normal effectiveRate (P0-3 Words rule).
      _speakFn(
        item.text,
        characterId: item.characterId,
        rate: (effectiveRate * 0.85).clamp(0.6, 1.2),
        onEnded: () {
          if (token != _runToken || !_isPlaying || _isPaused) return;
          _timer = Timer(const Duration(milliseconds: 350), () {
            if (token != _runToken || !_isPlaying || _isPaused) return;
            _speakFn(
              item.text,
              characterId: item.characterId,
              rate: effectiveRate,
              onEnded: afterPrimary,
            );
          });
        },
      );
    } else {
      _speakFn(
        item.text,
        characterId: item.characterId,
        rate: effectiveRate,
        onEnded: afterPrimary,
      );
    }
  }

  void _scheduleAdvance(int token, Duration pause) {
    if (token != _runToken || !_isPlaying || _isPaused) return;
    _timer = Timer(pause, () {
      if (token != _runToken || !_isPlaying || _isPaused) return;
      if (_currentIndex + 1 < _items.length) {
        _currentIndex++;
        notifyListeners();
        _playCurrent();
      } else {
        _finishSequence();
      }
    });
  }

  void _finishSequence() {
    _runToken++;
    _timer?.cancel();
    _isPlaying = false;
    _isPaused = false;
    _completed = true;
    notifyListeners();
    _onSequenceComplete?.call();
  }

  @override
  void dispose() {
    _runToken++;
    _timer?.cancel();
    _stopFn();
    super.dispose();
  }
}
