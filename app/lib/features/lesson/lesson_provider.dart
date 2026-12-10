import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import 'lesson_models.dart';

final courseLevelsProvider = FutureProvider<List<CourseLevel>>((ref) async {
  final apiClient = ref.watch(apiClientProvider);
  final data = await apiClient.getCourseLevels();
  final rawLevels = data['levels'] as List<dynamic>? ?? const [];
  return rawLevels
      .whereType<Map<String, dynamic>>()
      .map(CourseLevel.fromJson)
      .toList();
});

final lessonDetailProvider =
    FutureProvider.family<LessonDetail, String>((ref, lessonId) async {
  final apiClient = ref.watch(apiClientProvider);
  final data = await apiClient.getLessonDetail(lessonId);
  return LessonDetail.fromJson(data);
});
