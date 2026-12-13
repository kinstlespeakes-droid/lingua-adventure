import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../../core/storage/progress_storage_service.dart';
import '../../core/storage/star_ledger_service.dart';
import '../lesson/l1_curriculum_data.dart';

const String wordAlbumBoxName = 'word_album_v1';

enum WordMasteryStatus {
  newWord,
  reviewing,
  mastered,
}

extension WordMasteryStatusLabel on WordMasteryStatus {
  String get zhLabel {
    switch (this) {
      case WordMasteryStatus.newWord:
        return '新学';
      case WordMasteryStatus.reviewing:
        return '复习中';
      case WordMasteryStatus.mastered:
        return '已掌握';
    }
  }
}

/// Ebbinghaus review intervals in days (Section 3.2).
const List<int> ebbinghausIntervalsDays = [1, 3, 7, 14];

class WordReviewRecord {
  const WordReviewRecord({
    required this.stage,
    required this.nextReviewIso,
    required this.reviewCount,
  });

  factory WordReviewRecord.fromJson(Map<String, dynamic> json) => WordReviewRecord(
        stage: json['stage'] as int? ?? 0,
        nextReviewIso: json['next_review_iso'] as String? ?? '',
        reviewCount: json['review_count'] as int? ?? 0,
      );

  Map<String, dynamic> toJson() => {
        'stage': stage,
        'next_review_iso': nextReviewIso,
        'review_count': reviewCount,
      };

  final int stage;
  final String nextReviewIso;
  final int reviewCount;

  WordMasteryStatus get status {
    if (stage >= 2) return WordMasteryStatus.mastered;
    if (stage >= 1 || reviewCount > 0) return WordMasteryStatus.reviewing;
    return WordMasteryStatus.newWord;
  }
}

class WordAlbumState {
  const WordAlbumState({
    required this.collectedWords,
    required this.completedLessonAlbums,
    this.reviewRecords = const {},
  });

  final Set<String> collectedWords; // key: "$lessonId:$word"
  final Set<String> completedLessonAlbums; // lessonIds that triggered +1 star
  final Map<String, WordReviewRecord> reviewRecords;

  bool hasWord(String lessonId, String word) =>
      collectedWords.contains('$lessonId:${word.toLowerCase()}');

  WordMasteryStatus masteryOf(String lessonId, String word) {
    final rec = reviewRecords['$lessonId:${word.toLowerCase()}'];
    return rec?.status ?? WordMasteryStatus.newWord;
  }

  int get totalCollected => collectedWords.length;

  int get totalPossible => L1Curriculum.byLessonId.values
      .fold(0, (sum, c) => sum + c.allWords.length);

  int get masteredCount =>
      reviewRecords.values.where((r) => r.status == WordMasteryStatus.mastered).length;

  int get totalReviewCount =>
      reviewRecords.values.fold(0, (sum, r) => sum + r.reviewCount);

  List<String> get fullLessonIds {
    final out = <String>[];
    for (final entry in L1Curriculum.byLessonId.entries) {
      final allDone = entry.value.words.every(
        (w) => hasWord(entry.key, w.word),
      );
      if (allDone) {
        out.add(entry.key);
      }
    }
    return out;
  }

  WordAlbumState copyWith({
    Set<String>? collectedWords,
    Set<String>? completedLessonAlbums,
    Map<String, WordReviewRecord>? reviewRecords,
  }) {
    return WordAlbumState(
      collectedWords: collectedWords ?? this.collectedWords,
      completedLessonAlbums:
          completedLessonAlbums ?? this.completedLessonAlbums,
      reviewRecords: reviewRecords ?? this.reviewRecords,
    );
  }
}

abstract class WordAlbumStorage {
  WordAlbumState loadState();
  Future<void> saveState(WordAlbumState state);
}

class HiveWordAlbumStorage implements WordAlbumStorage {
  HiveWordAlbumStorage(this._box);

  final Box<String> _box;
  static const _wordsKey = 'collected_words';
  static const _albumsKey = 'completed_albums';
  static const _reviewsKey = 'review_records';

  @override
  WordAlbumState loadState() {
    Set<String> words = {};
    final rawWords = _box.get(_wordsKey);
    if (rawWords != null && rawWords.isNotEmpty) {
      try {
        words = (jsonDecode(rawWords) as List<dynamic>)
            .whereType<String>()
            .toSet();
      } catch (_) {}
    }

    Set<String> albums = {};
    final rawAlbums = _box.get(_albumsKey);
    if (rawAlbums != null && rawAlbums.isNotEmpty) {
      try {
        albums = (jsonDecode(rawAlbums) as List<dynamic>)
            .whereType<String>()
            .toSet();
      } catch (_) {}
    }

    final reviews = <String, WordReviewRecord>{};
    final rawReviews = _box.get(_reviewsKey);
    if (rawReviews != null && rawReviews.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawReviews) as Map<String, dynamic>;
        decoded.forEach((k, v) {
          if (v is Map<String, dynamic>) {
            reviews[k] = WordReviewRecord.fromJson(v);
          }
        });
      } catch (_) {}
    }

    return WordAlbumState(
      collectedWords: words,
      completedLessonAlbums: albums,
      reviewRecords: reviews,
    );
  }

  @override
  Future<void> saveState(WordAlbumState state) async {
    await _box.put(_wordsKey, jsonEncode(state.collectedWords.toList()));
    await _box.put(
      _albumsKey,
      jsonEncode(state.completedLessonAlbums.toList()),
    );
    await _box.put(
      _reviewsKey,
      jsonEncode(state.reviewRecords.map((k, v) => MapEntry(k, v.toJson()))),
    );
  }
}

final wordAlbumStorageProvider = Provider<WordAlbumStorage>((ref) {
  final box = Hive.box<String>(wordAlbumBoxName);
  return HiveWordAlbumStorage(box);
});

class WordAlbumNotifier extends StateNotifier<WordAlbumState> {
  WordAlbumNotifier(this._storage, this._ref) : super(_storage.loadState()) {
    _syncFromCompletedLessons();
  }

  final WordAlbumStorage _storage;
  final Ref _ref;

  /// Automatically lights up words for lessons already marked completed in ProgressStorage.
  void _syncFromCompletedLessons() {
    final progress = _ref.read(progressStorageProvider);
    final words = Set<String>.from(state.collectedWords);
    var changed = false;
    for (final entry in L1Curriculum.byLessonId.entries) {
      final p = progress.getProgress(entry.key);
      if (p.status == 'completed') {
        for (final w in entry.value.allWords) {
          if (words.add('${entry.key}:${w.word.toLowerCase()}')) {
            changed = true;
          }
        }
      }
    }
    if (changed) {
      final next = state.copyWith(collectedWords: words);
      _storage.saveState(next);
      state = next;
    }
  }

  /// Collects a word card; if this completes a lesson's 4 core words, awards +1 star via StarLedger.
  Future<bool> collectWord(String lessonId, String word) async {
    final key = '$lessonId:${word.toLowerCase()}';
    if (state.collectedWords.contains(key)) {
      return false;
    }
    final nextWords = {...state.collectedWords, key};
    final nextAlbums = Set<String>.from(state.completedLessonAlbums);
    var awardedLessonStar = false;

    final curriculum = L1Curriculum.forLesson(lessonId);
    final isLessonFull = curriculum.words.every(
      (w) => nextWords.contains('$lessonId:${w.word.toLowerCase()}'),
    );
    if (isLessonFull && !nextAlbums.contains(lessonId)) {
      nextAlbums.add(lessonId);
      awardedLessonStar = await _ref.read(starLedgerProvider.notifier).earnStars(
            source: '集满 $lessonId 单词收藏册',
            amount: 1,
            dedupKey: 'album_$lessonId',
          );
    }

    final nextState = state.copyWith(
      collectedWords: nextWords,
      completedLessonAlbums: nextAlbums,
    );
    await _storage.saveState(nextState);
    state = nextState;

    if (nextState.fullLessonIds.length >= L1Curriculum.byLessonId.length) {
      await _ref.read(starLedgerProvider.notifier).awardCrownBadge();
    }
    return awardedLessonStar;
  }

  /// Records an Ebbinghaus review attempt (1, 3, 7, 14 day intervals).
  Future<void> recordReview(String lessonId, String word, {required bool correct}) async {
    final key = '$lessonId:${word.toLowerCase()}';
    final prev = state.reviewRecords[key];
    final nextStage = correct
        ? ((prev?.stage ?? 0) + 1).clamp(0, ebbinghausIntervalsDays.length)
        : 0;
    final days = ebbinghausIntervalsDays[
        (nextStage > 0 ? nextStage - 1 : 0).clamp(0, ebbinghausIntervalsDays.length - 1)];
    final nextDue = DateTime.now().add(Duration(days: days)).toIso8601String();
    final updated = Map<String, WordReviewRecord>.from(state.reviewRecords);
    updated[key] = WordReviewRecord(
      stage: nextStage,
      nextReviewIso: nextDue,
      reviewCount: (prev?.reviewCount ?? 0) + 1,
    );
    final nextWords = {...state.collectedWords, key};
    final nextState = state.copyWith(
      collectedWords: nextWords,
      reviewRecords: updated,
    );
    await _storage.saveState(nextState);
    state = nextState;
  }
}

final wordAlbumProvider =
    StateNotifierProvider<WordAlbumNotifier, WordAlbumState>((ref) {
  final storage = ref.watch(wordAlbumStorageProvider);
  return WordAlbumNotifier(storage, ref);
});
