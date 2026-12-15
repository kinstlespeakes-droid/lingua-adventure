import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../storage/secure_storage_service.dart';

// TODO(sprint2): load API base URL from flavor/environment configuration file.
const String defaultApiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://localhost:8080',
);

/// HTTP client wrapper with JWT injection and automatic 401 silent re-login recovery.
class ApiClient {
  ApiClient({
    required TokenStorage tokenStorage,
    Dio? dio,
  })  : _tokenStorage = tokenStorage,
        _dio = dio ??
            Dio(
              BaseOptions(
                baseUrl: defaultApiBaseUrl,
                connectTimeout: const Duration(seconds: 5),
                receiveTimeout: const Duration(seconds: 10),
                headers: {'Content-Type': 'application/json'},
              ),
            ) {
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await _tokenStorage.readToken();
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
        onError: (err, handler) async {
          final status = err.response?.statusCode;
          final path = err.requestOptions.path;
          final alreadyRetried = err.requestOptions.extra['retried_401'] == true;
          if (status == 401 && !alreadyRetried && !path.contains('/auth/login')) {
            final refreshedToken = await _silentReLogin();
            if (refreshedToken != null && refreshedToken.isNotEmpty) {
              err.requestOptions.headers['Authorization'] =
                  'Bearer $refreshedToken';
              err.requestOptions.extra['retried_401'] = true;
              try {
                final retried = await _dio.fetch<dynamic>(err.requestOptions);
                return handler.resolve(retried);
              } catch (_) {
                // Fall through to original error if retry also fails.
              }
            }
          }
          handler.next(err);
        },
      ),
    );
  }

  final TokenStorage _tokenStorage;
  final Dio _dio;

  Dio get dio => _dio;

  Future<String?> _silentReLogin() async {
    // Only allow silent test-account re-login in debug/dev mode; release builds must never embed test credentials.
    if (!kDebugMode) {
      return null;
    }
    try {
      final freshDio = Dio(
        BaseOptions(
          baseUrl: _dio.options.baseUrl,
          connectTimeout: const Duration(seconds: 5),
          receiveTimeout: const Duration(seconds: 10),
          headers: {'Content-Type': 'application/json'},
        ),
      );
      final resp = await freshDio.post<Map<String, dynamic>>(
        '/api/v1/auth/login',
        data: const <String, dynamic>{
          'phone': '13800138000',
          'code': '123456',
        },
      );
      final data = resp.data ?? const <String, dynamic>{};
      final token = data['token'] as String? ?? '';
      final expiresAt = data['expires_at'] as int? ?? 0;
      if (token.isNotEmpty && expiresAt > 0) {
        await _tokenStorage.saveSession(
          token: token,
          expiresAtEpoch: expiresAt,
        );
        return token;
      }
    } catch (_) {
      // Ignore silent refresh failure.
    }
    return null;
  }

  Future<Map<String, dynamic>> login({
    required String phone,
    required String code,
  }) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/api/v1/auth/login',
      data: <String, dynamic>{
        'phone': phone,
        'code': code,
      },
    );
    return response.data ?? <String, dynamic>{};
  }

  Future<Map<String, dynamic>> getCourseLevels() async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/api/v1/courses/levels',
    );
    return response.data ?? <String, dynamic>{};
  }

  Future<Map<String, dynamic>> getLessonDetail(String lessonId) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/api/v1/lessons/$lessonId',
    );
    return response.data ?? <String, dynamic>{};
  }

  Future<Map<String, dynamic>> updateLessonProgress({
    required String lessonId,
    required int currentStep,
    required int playSeconds,
    required List<String> completedInteractions,
    required String status,
  }) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/api/v1/lessons/$lessonId/progress',
      data: <String, dynamic>{
        'current_step': currentStep,
        'play_seconds': playSeconds,
        'completed_interactions': completedInteractions,
        'status': status,
      },
    );
    return response.data ?? <String, dynamic>{};
  }

  Future<Map<String, dynamic>> scorePronunciation({
    required String targetText,
    required int audioDurationMs,
  }) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/api/v1/speech/score',
      data: <String, dynamic>{
        'target_text': targetText,
        'audio_duration_ms': audioDurationMs,
      },
    );
    return response.data ?? <String, dynamic>{};
  }

  Future<Map<String, dynamic>> scorePronunciationV2({
    required String word,
    required String audioBase64,
  }) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/api/v1/pronunciation/score',
      data: <String, dynamic>{
        'word': word,
        'audio': audioBase64,
      },
    );
    return response.data ?? <String, dynamic>{};
  }

  Future<Map<String, dynamic>> chatDialogue({
    required String lessonId,
    required String characterId,
    required String text,
  }) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/api/v1/dialogue/chat',
      data: <String, dynamic>{
        'lesson_id': lessonId,
        'character_id': characterId,
        'text': text,
      },
    );
    return response.data ?? <String, dynamic>{};
  }

  Future<Map<String, dynamic>> synthesizeTTS({
    required String characterId,
    required String text,
  }) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/api/v1/tts/speak',
      data: <String, dynamic>{
        'character_id': characterId,
        'text': text,
      },
    );
    return response.data ?? <String, dynamic>{};
  }

  Future<Map<String, dynamic>> recognizeSpeech({
    required String lessonId,
    required String audioBase64,
    List<String> hintPhrases = const [],
  }) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/api/v1/asr/recognize',
      data: <String, dynamic>{
        'lesson_id': lessonId,
        'audio': audioBase64,
        'hint_phrases': hintPhrases,
      },
    );
    return response.data ?? <String, dynamic>{};
  }

  Future<int> getUserStars() async {
    final response = await _dio.get<Map<String, dynamic>>('/api/v1/user/stars');
    return response.data?['stars'] as int? ?? 15;
  }

  Future<int> saveUserStars(int stars) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/api/v1/user/stars',
      data: <String, dynamic>{'stars': stars},
    );
    return response.data?['stars'] as int? ?? stars;
  }
}

final apiClientProvider = Provider<ApiClient>((ref) {
  final tokenStorage = ref.watch(tokenStorageProvider);
  return ApiClient(tokenStorage: tokenStorage);
});
