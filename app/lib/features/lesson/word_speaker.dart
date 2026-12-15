import 'word_speaker_stub.dart'
    if (dart.library.js_interop) 'word_speaker_web.dart';

/// Plays backend character-locked TTS audio (Luna female / Milo male / etc.) and WebAudio BGM.
class WordSpeaker {
  static void speak(
    String word, {
    String characterId = 'milo',
    String? audioUrl,
    double rate = 1.0,
    void Function()? onEnded,
  }) =>
      speakWordImpl(
        word,
        characterId: characterId,
        audioUrl: audioUrl,
        rate: rate,
        onEnded: onEnded,
      );

  static void stop() => stopWordImpl();

  static bool startBgm(String mode, String lessonId, {bool muted = false}) =>
      startBgmImpl(mode, lessonId, muted: muted);

  static void stopBgm() => stopBgmImpl();

  static void setBgmMuted(bool muted) => setBgmMutedImpl(muted);
}
