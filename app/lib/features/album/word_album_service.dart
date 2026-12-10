import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../../core/storage/progress_storage_service.dart';
import '../../core/storage/star_ledger_service.dart';
import '../lesson/l1_curriculum_data.dart';

const String wordAlbumBoxName = 'word_album_v1';

class WordAlbumState {
  const WordAlbumState({
    required this.collectedWords,
    required this.completedLessonAlbums,
  });

  final Set<String> collectedWords; // key: "$lessonId:$word"
  final Set<String> completedLessonAlbums; // lessonIds that triggered +1 star

  bool hasWord(String lessonId, String word) =>
      collectedWords.contains('$lessonId:${word.toLowerCase()}');

  int get totalCollected => collectedWords.length;

  int get totalPossible => L1Curriculum.byLessonId.values
      .fold(0, (sum, c) => sum + c.words.length);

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
  }) {
    return WordAlbumState(
      collectedWords: collectedWords ?? this.collectedWords,
      completedLessonAlbums:
          completedLessonAlbums ?? this.completedLessonAlbums,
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

    return WordAlbumState(
      collectedWords: words,
      completedLessonAlbums: albums,
    );
  }

  @override
  Future<void> saveState(WordAlbumState state) async {
    await _box.put(_wordsKey, jsonEncode(state.collectedWords.toList()));
    await _box.put(
      _albumsKey,
      jsonEncode(state.completedLessonAlbums.toList()),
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
        for (final w in entry.value.words) {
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

  /// Collects a word card; if this completes a lesson's 4 words, awards +1 star via StarLedger.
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
}

final wordAlbumProvider =
    StateNotifierProvider<WordAlbumNotifier, WordAlbumState>((ref) {
  final storage = ref.watch(wordAlbumStorageProvider);
  return WordAlbumNotifier(storage, ref);
});
