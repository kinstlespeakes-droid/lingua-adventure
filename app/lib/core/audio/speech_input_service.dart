import 'speech_input_stub.dart'
    if (dart.library.js_interop) 'speech_input_web.dart';

enum SpeechCaptureError {
  none,
  permissionDenied,
  unsupported,
  tooShort,
  emptyResult,
}

class SpeechCaptureResult {
  const SpeechCaptureResult({
    required this.transcript,
    required this.audioBase64,
    required this.replayUrl,
    required this.durationMs,
    this.error = SpeechCaptureError.none,
  });

  final String transcript;
  final String audioBase64;
  final String replayUrl;
  final int durationMs;
  final SpeechCaptureError error;

  bool get hasTranscript => transcript.trim().isNotEmpty;
}

abstract class SpeechInputDriver {
  Future<bool> startRecording();
  Future<SpeechCaptureResult> stopRecording({required int elapsedMs});
  void replay(String replayUrl);
}

class WebSpeechInputDriver implements SpeechInputDriver {
  @override
  Future<bool> startRecording() => startSpeechCaptureImpl();

  @override
  Future<SpeechCaptureResult> stopRecording({required int elapsedMs}) =>
      stopSpeechCaptureImpl(elapsedMs: elapsedMs);

  @override
  void replay(String replayUrl) => replaySpeechCaptureImpl(replayUrl);
}
