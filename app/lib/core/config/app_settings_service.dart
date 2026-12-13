import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../api/api_client.dart';

class AppSettingsState {
  const AppSettingsState({
    required this.ageGroup,
    required this.hasSelectedAgeGroup,
    required this.consentGiven,
    required this.consentDeclinedTrial,
    required this.childNickname,
    required this.testModeEnabled,
    required this.clickLockedUntilMs,
  });

  final String ageGroup; // '6-8' or '9-12'
  final bool hasSelectedAgeGroup;
  final bool consentGiven;
  final bool consentDeclinedTrial;
  final String childNickname;
  final bool testModeEnabled;
  final int clickLockedUntilMs;

  bool get isYounger => ageGroup == '6-8';
  bool get canRecordAudio => consentGiven && !consentDeclinedTrial;
  double get minTouchTarget => isYounger ? 64.0 : 56.0;

  AppSettingsState copyWith({
    String? ageGroup,
    bool? hasSelectedAgeGroup,
    bool? consentGiven,
    bool? consentDeclinedTrial,
    String? childNickname,
    bool? testModeEnabled,
    int? clickLockedUntilMs,
  }) {
    return AppSettingsState(
      ageGroup: ageGroup ?? this.ageGroup,
      hasSelectedAgeGroup: hasSelectedAgeGroup ?? this.hasSelectedAgeGroup,
      consentGiven: consentGiven ?? this.consentGiven,
      consentDeclinedTrial: consentDeclinedTrial ?? this.consentDeclinedTrial,
      childNickname: childNickname ?? this.childNickname,
      testModeEnabled: testModeEnabled ?? this.testModeEnabled,
      clickLockedUntilMs: clickLockedUntilMs ?? this.clickLockedUntilMs,
    );
  }
}

class AppSettingsNotifier extends StateNotifier<AppSettingsState> {
  AppSettingsNotifier(this._apiClient) : super(_loadInitial());

  static const String boxName = 'app_settings_v1';
  static const String analyticsBoxName = 'analytics_queue_v1';
  final ApiClient _apiClient;

  static AppSettingsState _loadInitial() {
    if (!Hive.isBoxOpen(boxName)) {
      return const AppSettingsState(
        ageGroup: '6-8',
        hasSelectedAgeGroup: true,
        consentGiven: true,
        consentDeclinedTrial: false,
        childNickname: '小朋友',
        testModeEnabled: false,
        clickLockedUntilMs: 0,
      );
    }
    final box = Hive.box<dynamic>(boxName);
    return AppSettingsState(
      ageGroup: (box.get('age_group') as String?) ?? '6-8',
      hasSelectedAgeGroup: (box.get('has_selected_age_group') as bool?) ?? false,
      consentGiven: (box.get('consent_given') as bool?) ?? false,
      consentDeclinedTrial: (box.get('consent_declined_trial') as bool?) ?? false,
      childNickname: (box.get('child_nickname') as String?) ?? '小朋友',
      testModeEnabled: (box.get('test_mode_enabled') as bool?) ?? false,
      clickLockedUntilMs: 0,
    );
  }

  /// 500ms anti-misclick guard for star/answer/spend actions.
  bool tryAcquireClickLock() {
    final now = DateTime.now().millisecondsSinceEpoch;
    if (now < state.clickLockedUntilMs) {
      return false;
    }
    state = state.copyWith(clickLockedUntilMs: now + 500);
    return true;
  }

  Future<void> setAgeGroup(String ageGroup, {bool syncCloud = true}) async {
    final normalized = ageGroup == '9-12' ? '9-12' : '6-8';
    state = state.copyWith(ageGroup: normalized, hasSelectedAgeGroup: true);
    if (Hive.isBoxOpen(boxName)) {
      final box = Hive.box<dynamic>(boxName);
      await box.put('age_group', normalized);
      await box.put('has_selected_age_group', true);
    }
    if (syncCloud) {
      unawaited(syncProfileToCloud());
    }
  }

  Future<void> setPrivacyConsent({required bool granted}) async {
    state = state.copyWith(
      consentGiven: granted,
      consentDeclinedTrial: !granted,
    );
    if (Hive.isBoxOpen(boxName)) {
      final box = Hive.box<dynamic>(boxName);
      await box.put('consent_given', granted);
      await box.put('consent_declined_trial', !granted);
    }
    if (granted) {
      unawaited(syncProfileToCloud());
    }
  }

  Future<void> setChildNickname(String nickname) async {
    final clean = nickname.trim().isEmpty ? '小朋友' : nickname.trim();
    state = state.copyWith(childNickname: clean);
    if (Hive.isBoxOpen(boxName)) {
      await Hive.box<dynamic>(boxName).put('child_nickname', clean);
    }
    unawaited(syncProfileToCloud());
  }

  Future<void> setTestModeEnabled(bool enabled) async {
    state = state.copyWith(testModeEnabled: enabled);
    if (Hive.isBoxOpen(boxName)) {
      await Hive.box<dynamic>(boxName).put('test_mode_enabled', enabled);
    }
  }

  /// Records desensitized North Star analytics events locally and uploads to /api/v1/analytics/event.
  Future<void> trackEvent(
    String eventName, {
    String? lessonId,
    int? durationSec,
    Map<String, String>? props,
  }) async {
    final payload = <String, dynamic>{
      'event_name': eventName,
      if (lessonId != null) 'lesson_id': lessonId,
      if (durationSec != null) 'duration_sec': durationSec,
      'props': {
        'age_group': state.ageGroup,
        ...?props,
      },
      'occurred_at': DateTime.now().toUtc().toIso8601String(),
    };
    if (Hive.isBoxOpen(analyticsBoxName)) {
      final box = Hive.box<dynamic>(analyticsBoxName);
      final raw = (box.get('queue') as List?)?.cast<String>() ?? <String>[];
      raw.add(jsonEncode(payload));
      if (raw.length > 100) {
        raw.removeAt(0);
      }
      await box.put('queue', raw);
    }
    try {
      await _apiClient.dio.post('/api/v1/analytics/event', data: payload);
    } catch (_) {
      // Offline-safe: kept in local queue.
    }
  }

  Future<void> syncProfileToCloud({int? stars, List<Map<String, dynamic>>? ledger}) async {
    try {
      await _apiClient.dio.put('/api/v1/sync/profile', data: {
        'child_nickname': state.childNickname,
        'age_group': state.ageGroup,
        'consent_given': state.consentGiven,
        'consent_at': DateTime.now().toUtc().toIso8601String(),
        if (stars != null) 'stars': stars,
        if (ledger != null) 'ledger': ledger,
      });
    } catch (e) {
      debugPrint('[sync] skipped cloud push: $e');
    }
  }

  Future<Map<String, dynamic>?> fetchCloudProfile() async {
    try {
      final resp = await _apiClient.dio.get('/api/v1/sync/profile');
      if (resp.data is Map<String, dynamic>) {
        final data = resp.data as Map<String, dynamic>;
        final cloudAge = data['age_group'] as String?;
        if (cloudAge == '6-8' || cloudAge == '9-12') {
          await setAgeGroup(cloudAge!, syncCloud: false);
        }
        final nick = data['child_nickname'] as String?;
        if (nick != null && nick.isNotEmpty) {
          state = state.copyWith(childNickname: nick);
        }
        return data;
      }
    } catch (_) {}
    return null;
  }

  Future<bool> deleteAllChildData() async {
    try {
      await _apiClient.dio.delete('/api/v1/user/child-data');
    } catch (_) {}
    for (final boxId in [
      boxName,
      analyticsBoxName,
      'lesson_progress_v2',
      'homework_state_v1',
      'star_ledger_v1',
      'word_album_v1',
      'daily_quests_v1',
      'dialogue_history_v1',
      'replay_clips_v1',
    ]) {
      if (Hive.isBoxOpen(boxId)) {
        await Hive.box<dynamic>(boxId).clear();
      }
    }
    state = const AppSettingsState(
      ageGroup: '6-8',
      hasSelectedAgeGroup: false,
      consentGiven: false,
      consentDeclinedTrial: false,
      childNickname: '小朋友',
      testModeEnabled: false,
      clickLockedUntilMs: 0,
    );
    return true;
  }
}

final appSettingsProvider =
    StateNotifierProvider<AppSettingsNotifier, AppSettingsState>((ref) {
  final api = ref.watch(apiClientProvider);
  return AppSettingsNotifier(api);
});
