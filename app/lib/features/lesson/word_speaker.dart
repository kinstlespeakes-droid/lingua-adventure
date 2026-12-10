import 'word_speaker_stub.dart'
    if (dart.library.js_interop) 'word_speaker_web.dart';

/// Plays backend character-locked TTS audio (Luna female / Milo male).
class WordSpeaker {
  static void speak(
    String word, {
    String characterId = 'milo',
    String? audioUrl,
  }) =>
      speakWordImpl(word, characterId: characterId, audioUrl: audioUrl);
}
