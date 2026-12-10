import 'dart:js_interop';

import '../../core/api/api_client.dart';

@JS('console.log')
external void _consoleLog(String msg);

@JS('speechSynthesis.getVoices')
external JSArray<JSObject> _getVoices();

@JS('Audio')
extension type _HtmlAudio._(JSObject _) implements JSObject {
  external factory _HtmlAudio(String src);
  external void pause();
  external JSPromise<JSAny?> play();
  external set currentTime(double value);
}

extension type _Voice._(JSObject _) implements JSObject {
  external String get name;
  external String get lang;
}

bool _loggedVoices = false;
_HtmlAudio? _activeAudio;

void _logBrowserVoicesOnce() {
  if (_loggedVoices) {
    return;
  }
  _loggedVoices = true;
  try {
    final voices = _getVoices().toDart;
    final zhVoices = <String>[];
    final allVoices = <String>[];
    for (final v in voices) {
      final info = _Voice._(v);
      final label = '${info.name} (${info.lang})';
      allVoices.add(label);
      if (info.lang.toLowerCase().contains('zh')) {
        zhVoices.add(label);
      }
    }
    _consoleLog('[TTS] Browser zh voices: ${zhVoices.join(", ")}');
    _consoleLog('[TTS] Browser all voices count=${allVoices.length}: ${allVoices.join(", ")}');
  } catch (_) {
    // Ignore if speechSynthesis is unavailable.
  }
}

String _resolveBackendAudioUrl(String text, String characterId) {
  final charId = characterId == 'luna' ? 'luna' : 'milo';
  final lower = text.trim().toLowerCase();
  String filename;
  if (lower == 'sun' || lower == 'morning' || lower == 'milk' || lower == 'brush') {
    filename = '$lower.wav';
  } else if (lower.contains('sun') || lower.contains('太阳')) {
    filename = 'reply_sun.wav';
  } else if (lower.contains('morning') || lower.contains('早上')) {
    filename = 'reply_morning.wav';
  } else if (lower.contains('milk') || lower.contains('牛奶')) {
    filename = 'reply_milk.wav';
  } else if (lower.contains('brush') || lower.contains('刷牙')) {
    filename = 'reply_brush.wav';
  } else {
    filename = 'reply_default.wav';
  }
  return '$defaultApiBaseUrl/static/audio/$charId/$filename';
}

void speakWordImpl(
  String word, {
  String characterId = 'milo',
  String? audioUrl,
}) {
  _logBrowserVoicesOnce();
  final resolvedUrl = (audioUrl != null && audioUrl.isNotEmpty)
      ? audioUrl
      : _resolveBackendAudioUrl(word, characterId);
  try {
    _activeAudio?.pause();
    final audio = _HtmlAudio(resolvedUrl);
    _activeAudio = audio;
    audio.play();
  } catch (_) {
    // Ignore autoplay restrictions before first user gesture.
  }
}
