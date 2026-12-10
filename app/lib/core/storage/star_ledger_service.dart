import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'homework_storage_service.dart';

const String starLedgerBoxName = 'star_ledger_v1';

/// Immutable star transaction entry recorded for parent transparency.
class StarLedgerEntry {
  const StarLedgerEntry({
    required this.id,
    required this.date,
    required this.source,
    required this.delta,
    required this.balanceAfter,
    this.dedupKey,
  });

  factory StarLedgerEntry.fromJson(Map<String, dynamic> json) {
    return StarLedgerEntry(
      id: json['id'] as String? ?? '',
      date: json['date'] as String? ?? '',
      source: json['source'] as String? ?? '',
      delta: json['delta'] as int? ?? 0,
      balanceAfter: json['balance_after'] as int? ?? 0,
      dedupKey: json['dedup_key'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'date': date,
        'source': source,
        'delta': delta,
        'balance_after': balanceAfter,
        if (dedupKey != null) 'dedup_key': dedupKey,
      };

  final String id;
  final String date; // YYYY-MM-DD
  final String source;
  final int delta;
  final int balanceAfter;
  final String? dedupKey;
}

class StarLedgerState {
  const StarLedgerState({
    required this.entries,
    required this.unlockedItems,
    required this.crownBadges,
    required this.sevenDayBadges,
  });

  factory StarLedgerState.initial() => const StarLedgerState(
        entries: [],
        unlockedItems: ['milo', 'luna'],
        crownBadges: 0,
        sevenDayBadges: 0,
      );

  final List<StarLedgerEntry> entries;
  final List<String> unlockedItems; // characters, stickers, skins
  final int crownBadges;
  final int sevenDayBadges;

  int get todayEarned {
    final today = todayDateKey();
    return entries
        .where((e) => e.date == today && e.delta > 0)
        .fold(0, (sum, e) => sum + e.delta);
  }

  int get todaySpent {
    final today = todayDateKey();
    return entries
        .where((e) => e.date == today && e.delta < 0)
        .fold(0, (sum, e) => sum + (-e.delta));
  }

  bool hasDedupKey(String key) => entries.any((e) => e.dedupKey == key);

  int todayGameRewardCount() {
    final today = todayDateKey();
    return entries
        .where(
          (e) =>
              e.date == today &&
              e.delta > 0 &&
              (e.dedupKey?.startsWith('game_${today}_') ?? false),
        )
        .length;
  }

  StarLedgerState copyWith({
    List<StarLedgerEntry>? entries,
    List<String>? unlockedItems,
    int? crownBadges,
    int? sevenDayBadges,
  }) {
    return StarLedgerState(
      entries: entries ?? this.entries,
      unlockedItems: unlockedItems ?? this.unlockedItems,
      crownBadges: crownBadges ?? this.crownBadges,
      sevenDayBadges: sevenDayBadges ?? this.sevenDayBadges,
    );
  }
}

String todayDateKey() {
  final now = DateTime.now();
  final y = now.year.toString().padLeft(4, '0');
  final m = now.month.toString().padLeft(2, '0');
  final d = now.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

abstract class StarLedgerStorage {
  StarLedgerState loadState();
  Future<void> saveState(StarLedgerState state);
}

class HiveStarLedgerStorage implements StarLedgerStorage {
  HiveStarLedgerStorage(this._box);

  final Box<String> _box;
  static const _entriesKey = 'entries';
  static const _itemsKey = 'unlocked_items';
  static const _crownsKey = 'crown_badges';
  static const _sevenDayKey = 'seven_day_badges';

  @override
  StarLedgerState loadState() {
    List<StarLedgerEntry> entries = [];
    final rawEntries = _box.get(_entriesKey);
    if (rawEntries != null && rawEntries.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawEntries) as List<dynamic>;
        entries = decoded
            .whereType<Map<String, dynamic>>()
            .map(StarLedgerEntry.fromJson)
            .toList();
      } catch (_) {}
    }

    List<String> unlocked = ['milo', 'luna'];
    final rawItems = _box.get(_itemsKey);
    if (rawItems != null && rawItems.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawItems) as List<dynamic>;
        unlocked = decoded.whereType<String>().toList();
        if (!unlocked.contains('milo')) unlocked.add('milo');
        if (!unlocked.contains('luna')) unlocked.add('luna');
      } catch (_) {}
    }

    final crowns = int.tryParse(_box.get(_crownsKey) ?? '0') ?? 0;
    final sevenDay = int.tryParse(_box.get(_sevenDayKey) ?? '0') ?? 0;

    return StarLedgerState(
      entries: entries,
      unlockedItems: unlocked,
      crownBadges: crowns,
      sevenDayBadges: sevenDay,
    );
  }

  @override
  Future<void> saveState(StarLedgerState state) async {
    await _box.put(
      _entriesKey,
      jsonEncode(state.entries.map((e) => e.toJson()).toList()),
    );
    await _box.put(_itemsKey, jsonEncode(state.unlockedItems));
    await _box.put(_crownsKey, state.crownBadges.toString());
    await _box.put(_sevenDayKey, state.sevenDayBadges.toString());
  }
}

final starLedgerStorageProvider = Provider<StarLedgerStorage>((ref) {
  final box = Hive.box<String>(starLedgerBoxName);
  return HiveStarLedgerStorage(box);
});

class StarLedgerNotifier extends StateNotifier<StarLedgerState> {
  StarLedgerNotifier(this._storage, this._ref) : super(_storage.loadState());

  final StarLedgerStorage _storage;
  final Ref _ref;

  /// Records star earnings with optional anti-farm dedupKey.
  Future<bool> earnStars({
    required String source,
    required int amount,
    String? dedupKey,
  }) async {
    if (amount <= 0) {
      return false;
    }
    if (dedupKey != null && state.hasDedupKey(dedupKey)) {
      return false;
    }
    await _ref.read(homeworkStateProvider.notifier).addBonusStars(amount);
    final newBalance = _ref.read(homeworkStateProvider).totalStars;
    final entry = StarLedgerEntry(
      id: 'earn_${DateTime.now().microsecondsSinceEpoch}',
      date: todayDateKey(),
      source: source,
      delta: amount,
      balanceAfter: newBalance,
      dedupKey: dedupKey,
    );
    final next = state.copyWith(entries: [entry, ...state.entries]);
    await _storage.saveState(next);
    state = next;
    return true;
  }

  /// Anti-farm: word match game only awards stars for the first 3 rounds per day.
  Future<bool> earnGameStars({
    required int stars,
    required int score,
  }) async {
    if (stars <= 0) {
      return false;
    }
    final count = state.todayGameRewardCount();
    if (count >= 3) {
      return false;
    }
    final today = todayDateKey();
    return earnStars(
      source: '单词消消乐 ($score分 · 今日第${count + 1}/3局)',
      amount: stars,
      dedupKey: 'game_${today}_${count + 1}',
    );
  }

  /// Spends stars via ledger; returns false if insufficient balance.
  Future<bool> spendStars({
    required String source,
    required int amount,
    String? unlockItemId,
  }) async {
    if (amount <= 0) {
      return false;
    }
    if (unlockItemId != null && state.unlockedItems.contains(unlockItemId)) {
      return true;
    }
    final ok = await _ref.read(homeworkStateProvider.notifier).deductStars(amount);
    if (!ok) {
      return false;
    }
    final newBalance = _ref.read(homeworkStateProvider).totalStars;
    final entry = StarLedgerEntry(
      id: 'spend_${DateTime.now().microsecondsSinceEpoch}',
      date: todayDateKey(),
      source: source,
      delta: -amount,
      balanceAfter: newBalance,
    );
    final nextItems = unlockItemId == null
        ? state.unlockedItems
        : [...state.unlockedItems, unlockItemId];
    final next = state.copyWith(
      entries: [entry, ...state.entries],
      unlockedItems: nextItems,
    );
    await _storage.saveState(next);
    state = next;
    return true;
  }

  Future<void> unlockFreeItem(String itemId) async {
    if (state.unlockedItems.contains(itemId)) {
      return;
    }
    final next = state.copyWith(
      unlockedItems: [...state.unlockedItems, itemId],
    );
    await _storage.saveState(next);
    state = next;
  }

  Future<void> awardCrownBadge() async {
    if (state.crownBadges > 0) {
      return;
    }
    final next = state.copyWith(crownBadges: 1);
    await _storage.saveState(next);
    state = next;
  }

  Future<void> awardSevenDayBadge() async {
    final next = state.copyWith(sevenDayBadges: state.sevenDayBadges + 1);
    await _storage.saveState(next);
    state = next;
  }
}

final starLedgerProvider =
    StateNotifierProvider<StarLedgerNotifier, StarLedgerState>((ref) {
  final storage = ref.watch(starLedgerStorageProvider);
  return StarLedgerNotifier(storage, ref);
});
