import 'speech_input_service.dart';

Future<bool> startSpeechCaptureImpl() async => false;

Future<SpeechCaptureResult> stopSpeechCaptureImpl({required int elapsedMs}) async {
  return SpeechCaptureResult(
    transcript: '',
    audioBase64: '',
    replayUrl: '',
    durationMs: elapsedMs,
    error: SpeechCaptureError.unsupported,
  );
}

void replaySpeechCaptureImpl(String replayUrl) {}
