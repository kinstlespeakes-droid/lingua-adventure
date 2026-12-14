/// Data models strictly mapped to backend snake_case Schema V1 JSON fields.
class ChoiceOption {
  const ChoiceOption({
    required this.id,
    required this.label,
    this.imageUrl = '',
    required this.isCorrect,
  });

  factory ChoiceOption.fromJson(Map<String, dynamic> json) {
    return ChoiceOption(
      id: json['id'] as String? ?? '',
      label: json['label'] as String? ?? '',
      imageUrl: json['image_url'] as String? ?? '',
      isCorrect: json['is_correct'] as bool? ?? false,
    );
  }

  final String id;
  final String label;
  final String imageUrl;
  final bool isCorrect;
}

class FallbackChoice {
  const FallbackChoice({
    required this.questionText,
    this.promptAudioUrl = '',
    required this.options,
  });

  factory FallbackChoice.fromJson(Map<String, dynamic> json) {
    final rawOptions = json['options'] as List<dynamic>? ?? const [];
    return FallbackChoice(
      questionText: json['question_text'] as String? ?? '',
      promptAudioUrl: json['prompt_audio_url'] as String? ?? '',
      options: rawOptions
          .whereType<Map<String, dynamic>>()
          .map(ChoiceOption.fromJson)
          .toList(),
    );
  }

  final String questionText;
  final String promptAudioUrl;
  final List<ChoiceOption> options;
}

class StepInteraction {
  const StepInteraction({
    required this.interactionId,
    required this.triggerAtSec,
    required this.pauseVideo,
    required this.overlayType,
    required this.stayTimeoutSec,
    required this.knowledgeId,
    this.questionText = '',
    this.options = const [],
    this.targetText = '',
    this.passScore = 60,
    this.starScore = 85,
    this.maxAsrFailBeforeFallback = 2,
    this.fallbackChoice,
  });

  factory StepInteraction.fromJson(Map<String, dynamic> json) {
    final rawOptions = json['options'] as List<dynamic>? ?? const [];
    final rawFallback = json['fallback_choice'] as Map<String, dynamic>?;
    return StepInteraction(
      interactionId: json['interaction_id'] as String? ?? '',
      triggerAtSec: json['trigger_at_sec'] as int? ?? 0,
      pauseVideo: json['pause_video'] as bool? ?? true,
      overlayType: json['overlay_type'] as String? ?? 'quiz_choice',
      stayTimeoutSec: json['stay_timeout_sec'] as int? ?? 15,
      knowledgeId: json['knowledge_id'] as String? ?? '',
      questionText: json['question_text'] as String? ?? '',
      options: rawOptions
          .whereType<Map<String, dynamic>>()
          .map(ChoiceOption.fromJson)
          .toList(),
      targetText: json['target_text'] as String? ?? '',
      passScore: json['pass_score'] as int? ?? 60,
      starScore: json['star_score'] as int? ?? 85,
      maxAsrFailBeforeFallback:
          json['max_asr_fail_before_fallback'] as int? ?? 2,
      fallbackChoice:
          rawFallback != null ? FallbackChoice.fromJson(rawFallback) : null,
    );
  }

  final String interactionId;
  final int triggerAtSec;
  final bool pauseVideo;
  final String overlayType;
  final int stayTimeoutSec;
  final String knowledgeId;
  final String questionText;
  final List<ChoiceOption> options;
  final String targetText;
  final int passScore;
  final int starScore;
  final int maxAsrFailBeforeFallback;
  final FallbackChoice? fallbackChoice;
}

class LessonStep {
  const LessonStep({
    required this.stepIndex,
    required this.stepId,
    required this.type,
    required this.title,
    required this.duration,
    this.resourceUrl = '',
    this.subtitleVtt = '',
    this.allowSpeed = const [0.75, 1.0],
    this.interactions = const [],
  });

  factory LessonStep.fromJson(Map<String, dynamic> json) {
    final rawSpeeds = json['allow_speed'] as List<dynamic>? ?? const [0.75, 1.0];
    final rawInteractions = json['interactions'] as List<dynamic>? ?? const [];
    return LessonStep(
      stepIndex: json['step_index'] as int? ?? 1,
      stepId: json['step_id'] as String? ?? '',
      type: json['type'] as String? ?? 'warmup_video',
      title: json['title'] as String? ?? '',
      duration: json['duration'] as int? ?? 0,
      resourceUrl: json['resource_url'] as String? ?? '',
      subtitleVtt: json['subtitle_vtt'] as String? ?? '',
      allowSpeed: rawSpeeds.whereType<num>().map((e) => e.toDouble()).toList(),
      interactions: rawInteractions
          .whereType<Map<String, dynamic>>()
          .map(StepInteraction.fromJson)
          .toList(),
    );
  }

  final int stepIndex;
  final String stepId;
  final String type;
  final String title;
  final int duration;
  final String resourceUrl;
  final String subtitleVtt;
  final List<double> allowSpeed;
  final List<StepInteraction> interactions;

  bool get isVideoStep =>
      type == 'warmup_video' ||
      type == 'story_video_overlay' ||
      (type == 'vocab_drill' && resourceUrl.isNotEmpty);
}

class LessonProgressData {
  const LessonProgressData({
    required this.currentStep,
    required this.playSeconds,
    required this.completedInteractions,
    required this.status,
    required this.updatedAt,
    this.completedUnits = const [],
  });

  factory LessonProgressData.initial() {
    return const LessonProgressData(
      currentStep: 1,
      playSeconds: 0,
      completedInteractions: [],
      status: 'in_progress',
      updatedAt: '',
      completedUnits: [],
    );
  }

  factory LessonProgressData.fromJson(Map<String, dynamic> json) {
    final rawCompleted =
        json['completed_interactions'] as List<dynamic>? ?? const [];
    final rawUnits = json['completed_units'] as List<dynamic>? ?? const [];
    return LessonProgressData(
      currentStep: json['current_step'] as int? ?? 1,
      playSeconds: json['play_seconds'] as int? ?? 0,
      completedInteractions: rawCompleted.map((e) => e.toString()).toList(),
      status: json['status'] as String? ?? 'in_progress',
      updatedAt: json['updated_at'] as String? ?? '',
      completedUnits: rawUnits.whereType<int>().toList(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'current_step': currentStep,
      'play_seconds': playSeconds,
      'completed_interactions': completedInteractions,
      'status': status,
      'updated_at': updatedAt,
      'completed_units': completedUnits,
    };
  }

  LessonProgressData copyWith({
    int? currentStep,
    int? playSeconds,
    List<String>? completedInteractions,
    String? status,
    String? updatedAt,
    List<int>? completedUnits,
  }) {
    return LessonProgressData(
      currentStep: currentStep ?? this.currentStep,
      playSeconds: playSeconds ?? this.playSeconds,
      completedInteractions:
          completedInteractions ?? this.completedInteractions,
      status: status ?? this.status,
      updatedAt: updatedAt ?? this.updatedAt,
      completedUnits: completedUnits ?? this.completedUnits,
    );
  }

  final int currentStep;
  final int playSeconds;
  final List<String> completedInteractions;
  final String status;
  final String updatedAt;
  final List<int> completedUnits;

  bool isUnitCompleted(int stepIndex) => completedUnits.contains(stepIndex);
  bool get allFiveUnitsCompleted =>
      completedUnits.toSet().containsAll(const [1, 2, 3, 4, 5]);

  /// Picks whichever progress snapshot has the newer updated_at timestamp.
  static LessonProgressData pickNewer(
    LessonProgressData local,
    LessonProgressData remote,
  ) {
    final localTime = DateTime.tryParse(local.updatedAt);
    final remoteTime = DateTime.tryParse(remote.updatedAt);
    if (localTime == null && remoteTime == null) {
      return remote.playSeconds > local.playSeconds ? remote : local;
    }
    if (localTime == null) {
      return remote;
    }
    if (remoteTime == null) {
      return local;
    }
    return localTime.isAfter(remoteTime) ? local : remote;
  }
}

class LessonSummary {
  const LessonSummary({
    required this.id,
    required this.level,
    required this.title,
    required this.lessonType,
    required this.duration,
  });

  factory LessonSummary.fromJson(Map<String, dynamic> json) {
    return LessonSummary(
      id: json['id'] as String? ?? '',
      level: json['level'] as String? ?? '',
      title: json['title'] as String? ?? '',
      lessonType: json['lesson_type'] as String? ?? 'standard_25m',
      duration: json['duration'] as int? ?? 0,
    );
  }

  final String id;
  final String level;
  final String title;
  final String lessonType;
  final int duration;
}

class CourseLevel {
  const CourseLevel({
    required this.level,
    required this.title,
    required this.lessons,
  });

  factory CourseLevel.fromJson(Map<String, dynamic> json) {
    final rawLessons = json['lessons'] as List<dynamic>? ?? const [];
    return CourseLevel(
      level: json['level'] as String? ?? '',
      title: json['title'] as String? ?? '',
      lessons: rawLessons
          .whereType<Map<String, dynamic>>()
          .map(LessonSummary.fromJson)
          .toList(),
    );
  }

  final String level;
  final String title;
  final List<LessonSummary> lessons;
}

class VocabItem {
  const VocabItem({
    required this.vocabId,
    required this.word,
    this.phonetic = '',
    this.meaningZh = '',
  });

  factory VocabItem.fromJson(Map<String, dynamic> json) {
    return VocabItem(
      vocabId: json['vocab_id'] as String? ?? '',
      word: json['word'] as String? ?? '',
      phonetic: json['phonetic'] as String? ?? '',
      meaningZh: json['meaning_zh'] as String? ?? '',
    );
  }

  final String vocabId;
  final String word;
  final String phonetic;
  final String meaningZh;
}

class LessonDetail {
  const LessonDetail({
    required this.schemaVersion,
    required this.id,
    required this.level,
    required this.title,
    required this.lessonType,
    required this.duration,
    required this.videoUrl,
    this.vocabList = const [],
    required this.steps,
    required this.progress,
  });

  factory LessonDetail.fromJson(Map<String, dynamic> json) {
    final rawSteps = json['steps'] as List<dynamic>? ?? const [];
    final rawVocab = json['vocab_list'] as List<dynamic>? ?? const [];
    final rawProgress = json['progress'] as Map<String, dynamic>?;
    return LessonDetail(
      schemaVersion: json['schema_version'] as String? ?? '1.0',
      id: json['id'] as String? ?? '',
      level: json['level'] as String? ?? 'L1',
      title: json['title'] as String? ?? '',
      lessonType: json['lesson_type'] as String? ?? 'standard_25m',
      duration: json['duration'] as int? ?? 0,
      videoUrl: json['video_url'] as String? ?? '',
      vocabList: rawVocab
          .whereType<Map<String, dynamic>>()
          .map(VocabItem.fromJson)
          .toList(),
      steps: rawSteps
          .whereType<Map<String, dynamic>>()
          .map(LessonStep.fromJson)
          .toList(),
      progress: rawProgress != null
          ? LessonProgressData.fromJson(rawProgress)
          : LessonProgressData.initial(),
    );
  }

  final String schemaVersion;
  final String id;
  final String level;
  final String title;
  final String lessonType;
  final int duration;
  final String videoUrl;
  final List<VocabItem> vocabList;
  final List<LessonStep> steps;
  final LessonProgressData progress;
}
