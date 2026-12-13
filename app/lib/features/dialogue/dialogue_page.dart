import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../character/character_3d_view.dart';
import '../character/character_avatar.dart';
import '../character/character_provider.dart';
import '../lesson/word_speaker.dart';
import '../quests/daily_quests_service.dart';
import 'dialogue_storage_service.dart';

/// Kid-friendly free dialogue page with per-character isolated Hive history.
class DialoguePage extends ConsumerStatefulWidget {
  const DialoguePage({
    super.key,
    this.lessonId = 'L1_02',
  });

  final String lessonId;

  @override
  ConsumerState<DialoguePage> createState() => _DialoguePageState();
}

class _DialoguePageState extends ConsumerState<DialoguePage> {
  static const Color _bgCream = Color(0xFFFFF8E7);
  static const Color _topBarColor = Color(0xFFFFE082);
  static const Color _orangeMain = Color(0xFFFF7043);
  static const Color _purpleMain = Color(0xFFAB47BC);
  static const Color _blueMain = Color(0xFF29B6F6);
  static const Color _inkDark = Color(0xFF2D2318);

  final TextEditingController _inputController = TextEditingController();
  late final DialogueStorage _dialogueStorage;
  List<DialogueMessage> _messages = [];
  String _loadedCharId = '';
  bool _isSending = false;
  bool _isRecording = false;
  DateTime? _recordStart;

  @override
  void initState() {
    super.initState();
    _dialogueStorage = ref.read(dialogueStorageProvider);
    final charState = ref.read(characterProvider);
    _loadHistoryForCharacter(charState.idString);
  }

  @override
  void dispose() {
    _inputController.dispose();
    super.dispose();
  }

  void _loadHistoryForCharacter(String charId) {
    final stored = _dialogueStorage.loadHistory(charId);
    if (stored.isNotEmpty) {
      _messages = stored;
    } else {
      final charEnum = CharacterId.values.firstWhere(
        (e) => e.name == charId,
        orElse: () => CharacterId.milo,
      );
      final greeting = charId == 'luna'
          ? 'Meow~ 我是温柔的 Luna 老师！试着问我 "What is sun?" 吧~'
          : (charId == 'milo'
              ? 'Roar! 我是元气小狮子 Milo！快问我关于 sun 或 morning 的问题吧！'
              : characterRoster[charEnum]!.greeting);
      _messages = [
        DialogueMessage(
          isUser: false,
          text: greeting,
          characterId: charId,
        ),
      ];
      _dialogueStorage.saveHistory(charId, _messages);
    }
    _loadedCharId = charId;
  }

  Future<void> _sendText(String rawText) async {
    final text = rawText.trim();
    if (text.isEmpty || _isSending) {
      return;
    }

    final charState = ref.read(characterProvider);
    final charId = charState.idString;
    _inputController.clear();

    setState(() {
      _messages = [
        ..._messages,
        DialogueMessage(isUser: true, text: text, characterId: charId),
      ];
      _isSending = true;
    });
    await _dialogueStorage.saveHistory(charId, _messages);

    try {
      final resp = await ref.read(apiClientProvider).chatDialogue(
            lessonId: widget.lessonId,
            characterId: charId,
            text: text,
          );
      final aiText = resp['ai_text'] as String? ??
          (charId == 'luna'
              ? "Meow~ Let's say 'sun' together! 我们一起念 sun~"
              : "Roar! Let's say 'sun' loudly! 大声念 sun 吧！");

      if (!mounted) {
        return;
      }

      if (aiText.contains('outside our class')) {
        ref.read(characterProvider.notifier).setMood(CharacterMood.correct);
      } else {
        ref.read(characterProvider.notifier).setMood(CharacterMood.happy);
      }

      setState(() {
        _messages = [
          ..._messages,
          DialogueMessage(isUser: false, text: aiText, characterId: charId),
        ];
        _isSending = false;
      });
      await _dialogueStorage.saveHistory(charId, _messages);
      if (!aiText.contains('outside our class')) {
        await ref
            .read(dailyQuestsProvider.notifier)
            .recordAction(DailyQuestType.chat1);
      }
      String? audioUrl;
      try {
        final ttsResp = await ref.read(apiClientProvider).synthesizeTTS(
              characterId: charId,
              text: aiText,
            );
        audioUrl = ttsResp['audio_url'] as String?;
      } catch (_) {
        // Fallback to deterministic backend static audio URL.
      }
      WordSpeaker.speak(aiText, characterId: charId, audioUrl: audioUrl);
    } catch (_) {
      if (!mounted) {
        return;
      }
      final fallback = charId == 'luna'
          ? "Meow~ Let's practice 'sun'! 我们先读一遍 sun 吧~"
          : "Roar! Let's practice 'sun' together! 一起大声念 sun！";
      setState(() {
        _messages = [
          ..._messages,
          DialogueMessage(isUser: false, text: fallback, characterId: charId),
        ];
        _isSending = false;
      });
      await _dialogueStorage.saveHistory(charId, _messages);
    }
  }

  void _startHoldVoice() {
    setState(() {
      _isRecording = true;
      _recordStart = DateTime.now();
    });
  }

  void _stopHoldVoice() {
    if (!_isRecording) {
      return;
    }
    final ms = _recordStart != null
        ? DateTime.now().difference(_recordStart!).inMilliseconds
        : 0;
    setState(() => _isRecording = false);
    if (ms >= 250) {
      _sendText('What is sun?');
    }
  }

  @override
  Widget build(BuildContext context) {
    final charState = ref.watch(characterProvider);
    if (_loadedCharId != charState.idString) {
      _loadHistoryForCharacter(charState.idString);
    }

    final isLuna = charState.selected == CharacterId.luna;
    final accent = isLuna ? _purpleMain : _orangeMain;

    return Scaffold(
      backgroundColor: _bgCream,
      appBar: AppBar(
        backgroundColor: _topBarColor,
        foregroundColor: _inkDark,
        elevation: 0,
        leading: IconButton(
          key: const Key('dialogue_back_button'),
          icon: const Icon(Icons.arrow_back_rounded, size: 28),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/home');
            }
          },
        ),
        title: Text(
          '和 ${charState.displayName} 自由对话',
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w900,
            color: _inkDark,
          ),
        ),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 16),
            child: Center(child: CharacterToggleSwitch()),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              // Left Character Showcase
              Expanded(
                flex: 2,
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(26),
                    border: Border.all(color: accent, width: 3),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Character3DView(
                        key: const Key('dialogue_teacher_3d'),
                        character: charState.selected,
                        mood: charState.mood,
                        size: 168,
                        framing: TeacherFraming.full,
                      ),
                      const SizedBox(height: 14),
                      Text(
                        charState.displayName,
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                          color: _inkDark,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        isLuna
                            ? '温柔女声 · 0.9x 轻声引导'
                            : (charState.selected == CharacterId.milo
                                ? '活力男声 · 1.0x 元气鼓励'
                                : '${charState.meta.voiceDesc} · ${charState.meta.personalityZh}'),
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: accent,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        alignment: WrapAlignment.center,
                        children: [
                          for (final q in [
                            'What is sun?',
                            'What is morning?',
                            'What is milk?',
                          ])
                            ActionChip(
                              key: Key('chip_$q'),
                              label: Text(
                                q,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              onPressed: () => _sendText(q),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 16),
              // Right Chat Area
              Expanded(
                flex: 4,
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(26),
                    border: Border.all(
                      color: const Color(0xFFFFCC80),
                      width: 2.5,
                    ),
                  ),
                  child: Column(
                    children: [
                      Expanded(
                        child: ListView.separated(
                          itemCount: _messages.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 12),
                          itemBuilder: (context, index) {
                            final msg = _messages[index];
                            final bubbleColor = msg.isUser
                                ? const Color(0xFFE1F5FE)
                                : (msg.characterId == 'luna'
                                    ? const Color(0xFFF3E5F5)
                                    : const Color(0xFFFFF3E0));
                            return Align(
                              alignment: msg.isUser
                                  ? Alignment.centerRight
                                  : Alignment.centerLeft,
                              child: Container(
                                constraints:
                                    const BoxConstraints(maxWidth: 520),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 18,
                                  vertical: 12,
                                ),
                                decoration: BoxDecoration(
                                  color: bubbleColor,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  msg.text,
                                  style: const TextStyle(
                                    fontSize: 19,
                                    fontWeight: FontWeight.w700,
                                    color: _inkDark,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Listener(
                            key: const Key('dialogue_mic_hold'),
                            onPointerDown: (_) => _startHoldVoice(),
                            onPointerUp: (_) => _stopHoldVoice(),
                            onPointerCancel: (_) => _stopHoldVoice(),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                              decoration: BoxDecoration(
                                color: _isRecording
                                    ? const Color(0xFFE53935)
                                    : _blueMain,
                                borderRadius: BorderRadius.circular(22),
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.mic_rounded,
                                    color: Colors.white,
                                    size: 24,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    _isRecording ? '松开发送' : '按住说话',
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              key: const Key('dialogue_text_input'),
                              controller: _inputController,
                              style: const TextStyle(fontSize: 18),
                              decoration: InputDecoration(
                                hintText: '问问课内单词，如 What is sun?',
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(22),
                                ),
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 12,
                                ),
                              ),
                              onSubmitted: _sendText,
                            ),
                          ),
                          const SizedBox(width: 10),
                          ElevatedButton(
                            key: const Key('dialogue_send_button'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: accent,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 22,
                                vertical: 14,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(22),
                              ),
                            ),
                            onPressed: _isSending
                                ? null
                                : () => _sendText(_inputController.text),
                            child: const Text(
                              '发送',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
