import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../../core/storage/star_ledger_service.dart';

const String dailyQuestsBoxName = 'daily_quests_v1';

enum DailyQuestType {
  followRead3,
  playGame1,
  chat1,
  reviewAlbum3,
}

class DailyQuestItem {
  const DailyQuestItem({
    required this.type,
    required this.title,
    required this.target,
    required this.progress,
  });

  factory DailyQuestItem.fromJson(Map<String, dynamic> json) {
    final typeName = json['type'] as String? ?? 'followRead3';
    final type = DailyQuestType.values.firstWhere(
      (e) => e.name == typeName,
      orElse: () => DailyQuestType.followRead3,
    );
    return DailyQuestItem(
      type: type,
      title: json['title'] as String? ?? '',
      target: json['target'] as int? ?? 1,
      progress: json['progress'] as int? ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
        'type': type.name,
        'title': title,
        'target': target,
        'progress': progress,
      };

  final DailyQuestType type;
  final String title;
  final int target;
  final int progress;

  bool get isCompleted => progress >= target;

  DailyQuestItem copyWith({int? progress}) => DailyQuestItem(
        type: type,
        title: title,
        target: target,
        progress: progress ?? this.progress,
      );
}

class DailyQuestsState {
  const DailyQuestsState({
    required this.dateKey,
    required this.quests,
    required this.rewardClaimedToday,
    required this.streakDays,
    required this.lastCompletedDate,
  });

  final String dateKey;
  final List<DailyQuestItem> quests;
  final bool rewardClaimedToday;
  final int streakDays;
  final String? lastCompletedDate;

  int get completedCount => quests.where((q) => q.isCompleted).length;
  int get totalCount => quests.length;
  bool get allCompleted => totalCount > 0 && completedCount == totalCount;

  DailyQuestsState copyWith({
    String? dateKey,
    List<DailyQuestItem>? quests,
    bool? rewardClaimedToday,
    int? streakDays,
    String? lastCompletedDate,
  }) {
    return DailyQuestsState(
      dateKey: dateKey ?? this.dateKey,
      quests: quests ?? this.quests,
      rewardClaimedToday: rewardClaimedToday ?? this.rewardClaimedToday,
      streakDays: streakDays ?? this.streakDays,
      lastCompletedDate: lastCompletedDate ?? this.lastCompletedDate,
    );
  }
}

List<DailyQuestItem> buildDailyQuestsForDate(String dateKey) {
  const reviewQuest = DailyQuestItem(
    type: DailyQuestType.reviewAlbum3,
    title: '复习收藏册里 3 张卡 (+1星)',
    target: 3,
    progress: 0,
  );
  final otherPool = [
    const DailyQuestItem(
      type: DailyQuestType.followRead3,
      title: '跟读 3 个词',
      target: 3,
      progress: 0,
    ),
    const DailyQuestItem(
      type: DailyQuestType.playGame1,
      title: '玩 1 局单词消消乐',
      target: 1,
      progress: 0,
    ),
    const DailyQuestItem(
      type: DailyQuestType.chat1,
      title: '和当前老师聊 1 句课内对话',
      target: 1,
      progress: 0,
    ),
  ];
  final seed = dateKey.hashCode.abs() % otherPool.length;
  return [
    reviewQuest,
    otherPool[seed % otherPool.length],
    otherPool[(seed + 1) % otherPool.length],
  ];
}

abstract class DailyQuestsStorage {
  DailyQuestsState loadState();
  Future<void> saveState(DailyQuestsState state);
}

class HiveDailyQuestsStorage implements DailyQuestsStorage {
  HiveDailyQuestsStorage(this._box);

  final Box<String> _box;
  static const _key = 'state';

  @override
  DailyQuestsState loadState() {
    final today = todayDateKey();
    final raw = _box.get(_key);
    if (raw != null && raw.isNotEmpty) {
      try {
        final map = jsonDecode(raw) as Map<String, dynamic>;
        final savedDate = map['date_key'] as String? ?? '';
        final streak = map['streak_days'] as int? ?? 0;
        final lastDone = map['last_completed_date'] as String?;

        if (savedDate == today) {
          final quests = (map['quests'] as List<dynamic>? ?? const [])
              .whereType<Map<String, dynamic>>()
              .map(DailyQuestItem.fromJson)
              .toList();
          if (quests.length == 3) {
            return DailyQuestsState(
              dateKey: today,
              quests: quests,
              rewardClaimedToday: map['reward_claimed_today'] as bool? ?? false,
              streakDays: streak,
              lastCompletedDate: lastDone,
            );
          }
        }
        // New day: preserve streak if completed yesterday, otherwise reset streak only (never touch stars).
        final yesterday = _yesterdayDateKey();
        final nextStreak = lastDone == yesterday ? streak : 0;
        return DailyQuestsState(
          dateKey: today,
          quests: buildDailyQuestsForDate(today),
          rewardClaimedToday: false,
          streakDays: nextStreak,
          lastCompletedDate: lastDone,
        );
      } catch (_) {}
    }
    return DailyQuestsState(
      dateKey: today,
      quests: buildDailyQuestsForDate(today),
      rewardClaimedToday: false,
      streakDays: 0,
      lastCompletedDate: null,
    );
  }

  String _yesterdayDateKey() {
    final yest = DateTime.now().subtract(const Duration(days: 1));
    final y = yest.year.toString().padLeft(4, '0');
    final m = yest.month.toString().padLeft(2, '0');
    final d = yest.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  @override
  Future<void> saveState(DailyQuestsState state) async {
    await _box.put(
      _key,
      jsonEncode({
        'date_key': state.dateKey,
        'quests': state.quests.map((q) => q.toJson()).toList(),
        'reward_claimed_today': state.rewardClaimedToday,
        'streak_days': state.streakDays,
        'last_completed_date': state.lastCompletedDate,
      }),
    );
  }
}

final dailyQuestsStorageProvider = Provider<DailyQuestsStorage>((ref) {
  final box = Hive.box<String>(dailyQuestsBoxName);
  return HiveDailyQuestsStorage(box);
});

class DailyQuestsNotifier extends StateNotifier<DailyQuestsState> {
  DailyQuestsNotifier(this._storage, this._ref) : super(_storage.loadState());

  final DailyQuestsStorage _storage;
  final Ref _ref;

  /// Increments progress for a quest type and awards +2 stars once all 3 complete.
  Future<bool> recordAction(DailyQuestType type, {int delta = 1}) async {
    var updated = false;
    var completedReview = false;
    final nextQuests = state.quests.map((q) {
      if (q.type == type && !q.isCompleted) {
        updated = true;
        final next = q.copyWith(progress: (q.progress + delta).clamp(0, q.target));
        if (type == DailyQuestType.reviewAlbum3 && next.isCompleted) {
          completedReview = true;
        }
        return next;
      }
      return q;
    }).toList();

    if (!updated) {
      return false;
    }

    if (completedReview) {
      final today = todayDateKey();
      await _ref.read(starLedgerProvider.notifier).earnStars(
            source: '完成今日艾宾浩斯复习任务',
            amount: 1,
            dedupKey: 'daily_review_$today',
          );
    }

    var nextState = state.copyWith(quests: nextQuests);
    var awardedAll = false;

    if (nextState.allCompleted && !nextState.rewardClaimedToday) {
      final today = todayDateKey();
      final earned = await _ref.read(starLedgerProvider.notifier).earnStars(
            source: '每日 3 个小任务全部完成',
            amount: 2,
            dedupKey: 'daily_quests_$today',
          );
      final nextStreak = nextState.lastCompletedDate == today
          ? nextState.streakDays
          : nextState.streakDays + 1;
      if (nextStreak >= 7 && nextStreak % 7 == 0) {
        await _ref.read(starLedgerProvider.notifier).awardSevenDayBadge();
      }
      nextState = nextState.copyWith(
        rewardClaimedToday: earned || nextState.rewardClaimedToday,
        streakDays: nextStreak,
        lastCompletedDate: today,
      );
      awardedAll = earned;
    }

    await _storage.saveState(nextState);
    state = nextState;
    return awardedAll;
  }
}

final dailyQuestsProvider =
    StateNotifierProvider<DailyQuestsNotifier, DailyQuestsState>((ref) {
  final storage = ref.watch(dailyQuestsStorageProvider);
  return DailyQuestsNotifier(storage, ref);
});
