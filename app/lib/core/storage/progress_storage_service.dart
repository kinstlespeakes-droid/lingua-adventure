import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../../features/lesson/lesson_models.dart';

const String lessonProgressBoxName = 'lesson_progress_v2';

/// Abstraction for per-lesson progress persistence (mockable in tests).
abstract class ProgressStorage {
  Future<void> saveProgress(String lessonId, LessonProgressData progress);
  LessonProgressData getProgress(String lessonId);
}

/// Stores serialized LessonProgressData JSON locally in Hive.
class HiveProgressStorage implements ProgressStorage {
  HiveProgressStorage(this._box);

  final Box<String> _box;

  @override
  Future<void> saveProgress(
    String lessonId,
    LessonProgressData progress,
  ) async {
    final clamped = progress.copyWith(
      playSeconds: progress.playSeconds < 0 ? 0 : progress.playSeconds,
      updatedAt: progress.updatedAt.isNotEmpty
          ? progress.updatedAt
          : DateTime.now().toUtc().toIso8601String(),
    );
    await _box.put(lessonId, jsonEncode(clamped.toJson()));
  }

  @override
  LessonProgressData getProgress(String lessonId) {
    final raw = _box.get(lessonId);
    if (raw == null || raw.isEmpty) {
      return LessonProgressData.initial();
    }
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return LessonProgressData.fromJson(map);
    } catch (_) {
      return LessonProgressData.initial();
    }
  }
}

final progressStorageProvider = Provider<ProgressStorage>((ref) {
  final box = Hive.box<String>(lessonProgressBoxName);
  return HiveProgressStorage(box);
});
