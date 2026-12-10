import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

const String dialogueHistoryBoxName = 'dialogue_history_v1';

class DialogueMessage {
  const DialogueMessage({
    required this.isUser,
    required this.text,
    required this.characterId,
  });

  factory DialogueMessage.fromJson(Map<String, dynamic> json) {
    return DialogueMessage(
      isUser: json['is_user'] as bool? ?? false,
      text: json['text'] as String? ?? '',
      characterId: json['character_id'] as String? ?? 'milo',
    );
  }

  Map<String, dynamic> toJson() => {
        'is_user': isUser,
        'text': text,
        'character_id': characterId,
      };

  final bool isUser;
  final String text;
  final String characterId;
}

abstract class DialogueStorage {
  List<DialogueMessage> loadHistory(String characterId);
  Future<void> saveHistory(String characterId, List<DialogueMessage> messages);
}

class HiveDialogueStorage implements DialogueStorage {
  HiveDialogueStorage(this._box);

  final Box<String> _box;

  @override
  List<DialogueMessage> loadHistory(String characterId) {
    final raw = _box.get(characterId);
    if (raw == null || raw.isEmpty) {
      return [];
    }
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .whereType<Map<String, dynamic>>()
          .map(DialogueMessage.fromJson)
          .toList();
    } catch (_) {
      return [];
    }
  }

  @override
  Future<void> saveHistory(
    String characterId,
    List<DialogueMessage> messages,
  ) async {
    await _box.put(
      characterId,
      jsonEncode(messages.map((m) => m.toJson()).toList()),
    );
  }
}

final dialogueStorageProvider = Provider<DialogueStorage>((ref) {
  final box = Hive.box<String>(dialogueHistoryBoxName);
  return HiveDialogueStorage(box);
});
