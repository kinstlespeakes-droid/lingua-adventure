import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

const String characterPrefsBoxName = 'character_prefs_v1';

enum CharacterId {
  milo,
  luna,
}

enum CharacterMood {
  happy,
  encourage,
  correct,
}

class CharacterState {
  const CharacterState({
    required this.selected,
    required this.mood,
  });

  final CharacterId selected;
  final CharacterMood mood;

  String get idString => selected == CharacterId.luna ? 'luna' : 'milo';
  String get displayName =>
      selected == CharacterId.luna ? 'Luna 老师' : 'Milo 小狮子';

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

  @override
  CharacterId loadSelected() {
    final val = _box.get(_key);
    return val == 'luna' ? CharacterId.luna : CharacterId.milo;
  }

  @override
  Future<void> saveSelected(CharacterId id) async {
    await _box.put(_key, id == CharacterId.luna ? 'luna' : 'milo');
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

  void setMood(CharacterMood mood) {
    if (state.mood != mood) {
      state = state.copyWith(mood: mood);
    }
  }
}

final characterProvider =
    StateNotifierProvider<CharacterNotifier, CharacterState>((ref) {
  final storage = ref.watch(characterStorageProvider);
  return CharacterNotifier(storage);
});
