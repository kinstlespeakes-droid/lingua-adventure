import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:material_ui/material_ui.dart';

import 'la3d_bridge.dart';

const String characterPrefsBoxName = 'character_prefs_v1';

enum CharacterId {
  milo,
  luna,
  bruno,
  ollie,
  ruby,
  mia,
}

enum CharacterMood {
  happy,
  encourage,
  correct,
}

class CharacterMeta {
  const CharacterMeta({
    required this.id,
    required this.name,
    required this.emoji,
    required this.animalZh,
    required this.personalityZh,
    required this.voiceDesc,
    required this.unlockStars,
    required this.accentColor,
    required this.greeting,
    required this.sampleWord,
  });

  final CharacterId id;
  final String name;
  final String emoji;
  final String animalZh;
  final String personalityZh;
  final String voiceDesc;
  final int unlockStars; // 0 = free default
  final Color accentColor;
  final String greeting;

  /// Word whose pre-recorded backend wav is used for the free voice preview.
  final String sampleWord;

  String get idString => id.name;
}

/// Central character roster table: changing a name/animal here updates all references.
const Map<CharacterId, CharacterMeta> characterRoster = {
  CharacterId.milo: CharacterMeta(
    id: CharacterId.milo,
    name: 'Milo',
    emoji: '🦁',
    animalZh: '小狮子',
    personalityZh: '元气热情',
    voiceDesc: '活力男声 · 1.0x',
    unlockStars: 0,
    accentColor: Color(0xFFFF7043),
    greeting: 'Roar! 我是元气小狮子 Milo！快问我课内单词吧！',
    sampleWord: 'sun',
  ),
  CharacterId.luna: CharacterMeta(
    id: CharacterId.luna,
    name: 'Luna',
    emoji: '🐱',
    animalZh: '小猫',
    personalityZh: '温柔耐心',
    voiceDesc: '温柔女声 · 0.9x',
    unlockStars: 0,
    accentColor: Color(0xFFAB47BC),
    greeting: 'Meow~ 我是温柔的 Luna 老师~ 轻轻问我课内单词吧~',
    sampleWord: 'morning',
  ),
  CharacterId.bruno: CharacterMeta(
    id: CharacterId.bruno,
    name: 'Bruno',
    emoji: '🐻',
    animalZh: '小熊',
    personalityZh: '沉稳可靠',
    voiceDesc: '温暖低男声 · 0.95x',
    unlockStars: 30,
    accentColor: Color(0xFF8D6E63),
    greeting: 'Hmm~ 我是沉稳的小熊 Bruno！一步步跟我学英语吧！',
    sampleWord: 'sun',
  ),
  CharacterId.ruby: CharacterMeta(
    id: CharacterId.ruby,
    name: 'Ruby',
    emoji: '🐰',
    animalZh: '小兔子',
    personalityZh: '活泼开朗',
    voiceDesc: '明亮女声 · 1.05x',
    unlockStars: 30,
    accentColor: Color(0xFFEC407A),
    greeting: 'Yay! 我是活泼的小兔子 Ruby！一起蹦蹦跳跳学单词！',
    sampleWord: 'morning',
  ),
  CharacterId.ollie: CharacterMeta(
    id: CharacterId.ollie,
    name: 'Ollie',
    emoji: '🦉',
    animalZh: '小猫头鹰',
    personalityZh: '好奇爱提问',
    voiceDesc: '清亮男声 · 1.0x',
    unlockStars: 60,
    accentColor: Color(0xFF5C6BC0),
    greeting: 'Hoo-hoo! 我是好奇宝宝 Ollie！快来问我各种单词问题！',
    sampleWord: 'milk',
  ),
  CharacterId.mia: CharacterMeta(
    id: CharacterId.mia,
    name: 'Mia',
    emoji: '🐼',
    animalZh: '小熊猫',
    personalityZh: '温柔治愈',
    voiceDesc: '柔和女声 · 0.85x',
    unlockStars: 60,
    accentColor: Color(0xFF26A69A),
    greeting: 'Aww~ 我是小熊猫 Mia~ 抱着竹子陪你温柔地学英语~',
    sampleWord: 'brush',
  ),
};

class CharacterState {
  const CharacterState({
    required this.selected,
    required this.mood,
  });

  final CharacterId selected;
  final CharacterMood mood;

  CharacterMeta get meta => characterRoster[selected]!;
  String get idString => selected.name;
  String get displayName => '${meta.name} ${meta.animalZh}';

  CharacterState copyWith({
    CharacterId? selected,
    CharacterMood? mood,
  }) {
    return CharacterState(
      selected: selected ?? this.selected,
      mood: mood ?? this.mood,
    );
  }
}

abstract class CharacterStorage {
  CharacterId loadSelected();
  Future<void> saveSelected(CharacterId id);
}

class HiveCharacterStorage implements CharacterStorage {
  HiveCharacterStorage(this._box);

  final Box<String> _box;
  static const _key = 'selected_character';
  static const _parentDefaultKey = 'parent_default_character';

  @override
  CharacterId loadSelected() {
    final val = _box.get(_key) ?? _box.get(_parentDefaultKey);
    return CharacterId.values.firstWhere(
      (e) => e.name == val,
      orElse: () => CharacterId.milo,
    );
  }

  @override
  Future<void> saveSelected(CharacterId id) async {
    await _box.put(_key, id.name);
  }

  CharacterId loadParentDefault() {
    final val = _box.get(_parentDefaultKey);
    return CharacterId.values.firstWhere(
      (e) => e.name == val,
      orElse: () => CharacterId.milo,
    );
  }

  Future<void> saveParentDefault(CharacterId id) async {
    await _box.put(_parentDefaultKey, id.name);
  }
}

final characterStorageProvider = Provider<CharacterStorage>((ref) {
  final box = Hive.box<String>(characterPrefsBoxName);
  return HiveCharacterStorage(box);
});

class CharacterNotifier extends StateNotifier<CharacterState> {
  CharacterNotifier(this._storage)
      : super(
          CharacterState(
            selected: _storage.loadSelected(),
            mood: CharacterMood.happy,
          ),
        );

  final CharacterStorage _storage;

  Future<void> selectCharacter(CharacterId id) async {
    await _storage.saveSelected(id);
    state = state.copyWith(selected: id, mood: CharacterMood.happy);
  }

  void setMood(CharacterMood mood, {String? clip}) {
    // 3D: every call re-triggers the matching one-shot clip on the current teacher
    // (happy = jump/arms up, encourage = nod + wave; CharacterMood.correct is the
    // "纠正/再读一次" state, so it also plays the encourage clip).
    La3dBridge.playTeacherClip(state.idString, clip ?? clipForMood(mood));
    if (state.mood != mood) {
      state = state.copyWith(mood: mood);
    }
  }

  static String clipForMood(CharacterMood mood) {
    switch (mood) {
      case CharacterMood.happy:
        return 'happy';
      case CharacterMood.encourage:
      case CharacterMood.correct:
        return 'encourage';
    }
  }
}

final characterProvider =
    StateNotifierProvider<CharacterNotifier, CharacterState>((ref) {
  final storage = ref.watch(characterStorageProvider);
  return CharacterNotifier(storage);
});

/// Parent-only test switch: temporarily treats every teacher as unlocked for
/// voice auditioning. Never touches star balance, ledger or purchased items.
class ParentTestUnlockNotifier extends StateNotifier<bool> {
  ParentTestUnlockNotifier() : super(_load());

  static const _key = 'parent_test_unlock_all';

  static bool _load() {
    if (!Hive.isBoxOpen(characterPrefsBoxName)) {
      return false;
    }
    if (!Hive.isBoxOpen(characterPrefsBoxName)) return false;
    return Hive.box<String>(characterPrefsBoxName).get(_key) == 'true';
  }

  Future<void> setEnabled(bool enabled) async {
    state = enabled;
    if (Hive.isBoxOpen(characterPrefsBoxName)) {
      await Hive.box<String>(characterPrefsBoxName)
          .put(_key, enabled.toString());
    }
  }
}

final parentTestUnlockAllProvider =
    StateNotifierProvider<ParentTestUnlockNotifier, bool>(
  (ref) => ParentTestUnlockNotifier(),
);

/// True when a teacher is free, bought via the star ledger, or parent test mode is on.
bool isTeacherUsable(
  CharacterMeta meta,
  List<String> unlockedItems, {
  required bool testUnlockAll,
}) {
  return meta.unlockStars == 0 ||
      unlockedItems.contains(meta.idString) ||
      testUnlockAll;
}
