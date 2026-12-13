import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../api/api_client.dart';

const String homeworkBoxName = 'homework_state_v1';
const int defaultInitialStars = 15;
const int homeworkRewardStars = 5;

class WrongQuestionItem {
  const WrongQuestionItem({
    required this.questionTitle,
    required this.yourAnswer,
    required this.correctAnswer,
    this.category = '认读错',
  });

  factory WrongQuestionItem.fromJson(Map<String, dynamic> json) {
    return WrongQuestionItem(
      questionTitle: json['question_title'] as String? ?? '',
      yourAnswer: json['your_answer'] as String? ?? '',
      correctAnswer: json['correct_answer'] as String? ?? '',
      category: json['category'] as String? ?? '认读错',
    );
  }

  Map<String, dynamic> toJson() => {
        'question_title': questionTitle,
        'your_answer': yourAnswer,
        'correct_answer': correctAnswer,
        'category': category,
      };

  final String questionTitle;
  final String yourAnswer;
  final String correctAnswer;
  final String category; // 听辨错 | 认读错 | 发音错
}

class HomeworkState {
  const HomeworkState({
    required this.completedCount,
    required this.totalCount,
    required this.lastScore,
    required this.earnedStars,
    required this.totalStars,
    required this.starsRewarded,
    required this.wrongItems,
    this.completedLessonIds = const [],
  });

  factory HomeworkState.initial() => const HomeworkState(
        completedCount: 0,
        totalCount: 3,
        lastScore: 0,
        earnedStars: 0,
        totalStars: defaultInitialStars,
        starsRewarded: false,
        wrongItems: [],
        completedLessonIds: [],
      );

  factory HomeworkState.fromJson(Map<String, dynamic> json) {
    final rawWrong = json['wrong_items'] as List<dynamic>? ?? const [];
    final rawLessons =
        json['completed_lesson_ids'] as List<dynamic>? ?? const [];
    return HomeworkState(
      completedCount: json['completed_count'] as int? ?? 0,
      totalCount: json['total_count'] as int? ?? 3,
      lastScore: json['last_score'] as int? ?? 0,
      earnedStars: json['earned_stars'] as int? ?? 0,
      totalStars: json['total_stars'] as int? ?? defaultInitialStars,
      starsRewarded: json['stars_rewarded'] as bool? ?? false,
      wrongItems: rawWrong
          .whereType<Map<String, dynamic>>()
          .map(WrongQuestionItem.fromJson)
          .toList(),
      completedLessonIds: rawLessons.map((e) => e.toString()).toList(),
    );
  }

  Map<String, dynamic> toJson() => {
        'completed_count': completedCount,
        'total_count': totalCount,
        'last_score': lastScore,
        'earned_stars': earnedStars,
        'total_stars': totalStars,
        'stars_rewarded': starsRewarded,
        'wrong_items': wrongItems.map((e) => e.toJson()).toList(),
        'completed_lesson_ids': completedLessonIds,
      };

  bool get isAllCompleted => completedCount >= totalCount;

  final int completedCount;
  final int totalCount;
  final int lastScore;
  final int earnedStars;
  final int totalStars;
  final bool starsRewarded;
  final List<WrongQuestionItem> wrongItems;
  final List<String> completedLessonIds;
}

abstract class HomeworkStorage {
  HomeworkState loadState();
  Future<void> saveState(HomeworkState state);
}

class HiveHomeworkStorage implements HomeworkStorage {
  HiveHomeworkStorage(this._box);

  final Box<String> _box;
  static const _key = 'l1_02_homework';

  @override
  HomeworkState loadState() {
    final raw = _box.get(_key);
    if (raw == null || raw.isEmpty) {
      return HomeworkState.initial();
    }
    try {
      return HomeworkState.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return HomeworkState.initial();
    }
  }

  @override
  Future<void> saveState(HomeworkState state) async {
    await _box.put(_key, jsonEncode(state.toJson()));
  }
}

final homeworkStorageProvider = Provider<HomeworkStorage>((ref) {
  final box = Hive.box<String>(homeworkBoxName);
  return HiveHomeworkStorage(box);
});

class HomeworkNotifier extends StateNotifier<HomeworkState> {
  HomeworkNotifier(this._storage, this._apiClient) : super(_storage.loadState());

  final HomeworkStorage _storage;
  final ApiClient _apiClient;

  /// Grants +5 stars on first completion only; repeat attempts do not duplicate stars.
  Future<void> completeHomework({
    required int score,
    required List<WrongQuestionItem> wrongItems,
    String lessonId = 'L1_02',
  }) async {
    final firstTime = !state.starsRewarded;
    final nextTotalStars =
        firstTime ? state.totalStars + homeworkRewardStars : state.totalStars;
    final updatedLessons = {
      ...state.completedLessonIds,
      lessonId,
    }.toList();

    final next = HomeworkState(
      completedCount: 3,
      totalCount: 3,
      lastScore: score,
      earnedStars: homeworkRewardStars,
      totalStars: nextTotalStars,
      starsRewarded: true,
      wrongItems: wrongItems,
      completedLessonIds: updatedLessons,
    );
    await _storage.saveState(next);
    state = next;

    try {
      await _apiClient.saveUserStars(nextTotalStars);
    } catch (_) {
      // Local Hive state remains authoritative if offline.
    }
  }

  Future<void> addBonusStars(int stars) async {
    if (stars <= 0) {
      return;
    }
    final nextTotalStars = state.totalStars + stars;
    final next = HomeworkState(
      completedCount: state.completedCount,
      totalCount: state.totalCount,
      lastScore: state.lastScore,
      earnedStars: state.earnedStars,
      totalStars: nextTotalStars,
      starsRewarded: state.starsRewarded,
      wrongItems: state.wrongItems,
      completedLessonIds: state.completedLessonIds,
    );
    await _storage.saveState(next);
    state = next;
    try {
      await _apiClient.saveUserStars(nextTotalStars);
    } catch (_) {
      // Non-fatal offline fallback.
    }
  }

  Future<bool> deductStars(int stars) async {
    if (stars <= 0 || state.totalStars < stars) {
      return false;
    }
    final nextTotalStars = state.totalStars - stars;
    final next = HomeworkState(
      completedCount: state.completedCount,
      totalCount: state.totalCount,
      lastScore: state.lastScore,
      earnedStars: state.earnedStars,
      totalStars: nextTotalStars,
      starsRewarded: state.starsRewarded,
      wrongItems: state.wrongItems,
      completedLessonIds: state.completedLessonIds,
    );
    await _storage.saveState(next);
    state = next;
    try {
      await _apiClient.saveUserStars(nextTotalStars);
    } catch (_) {
      // Non-fatal offline fallback.
    }
    return true;
  }
}

final homeworkStateProvider =
    StateNotifierProvider<HomeworkNotifier, HomeworkState>((ref) {
  final storage = ref.watch(homeworkStorageProvider);
  final apiClient = ref.watch(apiClientProvider);
  return HomeworkNotifier(storage, apiClient);
});
