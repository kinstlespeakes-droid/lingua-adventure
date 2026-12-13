import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

const String replayBoxName = 'follow_read_replays_v1';

/// Local-only follow-read recording clip stored on device (never uploaded).
class LocalReplayClip {
  const LocalReplayClip({
    required this.id,
    required this.lessonId,
    required this.lessonTitle,
    required this.stepTitle,
    required this.targetText,
    required this.score,
    required this.durationMs,
    required this.createdAt,
  });

  factory LocalReplayClip.fromJson(Map<String, dynamic> json) {
    return LocalReplayClip(
      id: json['id'] as String? ?? '',
      lessonId: json['lesson_id'] as String? ?? 'L1_02',
      lessonTitle: json['lesson_title'] as String? ?? '',
      stepTitle: json['step_title'] as String? ?? '',
      targetText: json['target_text'] as String? ?? '',
      score: json['score'] as int? ?? 0,
      durationMs: json['duration_ms'] as int? ?? 0,
      createdAt: json['created_at'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'lesson_id': lessonId,
        'lesson_title': lessonTitle,
        'step_title': stepTitle,
        'target_text': targetText,
        'score': score,
        'duration_ms': durationMs,
        'created_at': createdAt,
      };

  final String id;
  final String lessonId;
  final String lessonTitle;
  final String stepTitle;
  final String targetText;
  final int score;
  final int durationMs;
  final String createdAt;
}

abstract class ReplayStorage {
  List<LocalReplayClip> loadClips();
  Future<void> saveClips(List<LocalReplayClip> clips);
}

class HiveReplayStorage implements ReplayStorage {
  HiveReplayStorage(this._box);

  final Box<String> _box;
  static const _key = 'clips';

  @override
  List<LocalReplayClip> loadClips() {
    final raw = _box.get(_key);
    if (raw == null || raw.isEmpty) {
      return [];
    }
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .whereType<Map<String, dynamic>>()
          .map(LocalReplayClip.fromJson)
          .toList();
    } catch (_) {
      return [];
    }
  }

  @override
  Future<void> saveClips(List<LocalReplayClip> clips) async {
    await _box.put(_key, jsonEncode(clips.map((c) => c.toJson()).toList()));
  }
}

class _MemoryReplayStorage implements ReplayStorage {
  List<LocalReplayClip> _clips = const [];
  @override
  List<LocalReplayClip> loadClips() => _clips;
  @override
  Future<void> saveClips(List<LocalReplayClip> clips) async => _clips = clips;
}

final replayStorageProvider = Provider<ReplayStorage>((ref) {
  if (!Hive.isBoxOpen(replayBoxName)) {
    return _MemoryReplayStorage();
  }
  final box = Hive.box<String>(replayBoxName);
  return HiveReplayStorage(box);
});

class ReplayNotifier extends StateNotifier<List<LocalReplayClip>> {
  ReplayNotifier(this._storage) : super(_storage.loadClips());

  final ReplayStorage _storage;

  Future<void> addClip(LocalReplayClip clip) async {
    final next = [clip, ...state];
    await _storage.saveClips(next);
    state = next;
  }

  Future<void> deleteClip(String id) async {
    final next = state.where((c) => c.id != id).toList();
    await _storage.saveClips(next);
    state = next;
  }
}

final replayListProvider =
    StateNotifierProvider<ReplayNotifier, List<LocalReplayClip>>((ref) {
  final storage = ref.watch(replayStorageProvider);
  return ReplayNotifier(storage);
});
