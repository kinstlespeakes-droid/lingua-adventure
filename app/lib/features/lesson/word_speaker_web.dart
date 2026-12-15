import 'dart:js_interop';

import '../../core/api/api_client.dart';
import '../character/la3d_bridge.dart';
import '../character/lipsync.dart';

@JS('console.log')
external void _consoleLog(String msg);

@JS('speechSynthesis.getVoices')
external JSArray<JSObject> _getVoices();

@JS('Audio')
extension type _HtmlAudio._(JSObject _) implements JSObject {
  external factory _HtmlAudio(String src);
  external set playbackRate(double value);
  external void pause();
  external void addEventListener(String type, JSFunction listener);
  external JSPromise<JSAny?> play();
}

extension type _Voice._(JSObject _) implements JSObject {
  external String get name;
  external String get lang;
}

bool _loggedVoices = false;
_HtmlAudio? _activeAudio;

const Set<String> _knownWordWavs = {
  'sun', 'morning', 'milk', 'brush',
  'cow', 'pig', 'duck', 'sheep',
  'red', 'blue', 'yellow', 'green',
  'one', 'two', 'three', 'four',
  'mom', 'dad', 'sister', 'brother',
  'apple', 'banana', 'grape', 'orange',
  'book', 'pen', 'desk', 'bag',
  'sunny', 'rainy', 'windy', 'cloudy',
  'ball', 'car', 'doll', 'kite',
  'eye', 'ear', 'nose', 'hand',
  'moon', 'star', 'bed', 'sleep',
};

void _logBrowserVoicesOnce() {
  if (_loggedVoices) {
    return;
  }
  _loggedVoices = true;
  try {
    final voices = _getVoices().toDart;
    final zhVoices = <String>[];
    for (final v in voices) {
      final info = _Voice._(v);
      if (info.lang.toLowerCase().contains('zh')) {
        zhVoices.add('${info.name} (${info.lang})');
      }
    }
    _consoleLog('[TTS] Browser zh voices: ${zhVoices.join(", ")}');
  } catch (_) {}
}

String _resolveBackendAudioUrl(String text, String characterId) {
  const supported = {'milo', 'luna', 'bruno', 'ollie', 'ruby', 'mia'};
  final charId = supported.contains(characterId) ? characterId : 'milo';
  // Bruno / Ollie / Ruby / Mia only ship 9 wavs (4 L1_02 words + 5 replies),
  // matching server/internal/tts/service.go so preview == post-unlock voice.
  final isNew4 = charId != 'milo' && charId != 'luna';
  final clean = text.trim().toLowerCase().replaceAll(RegExp(r'[^a-z]'), '');
  String filename;
  if (isNew4 && const {'sun', 'morning', 'milk', 'brush'}.contains(clean)) {
    filename = '$clean.wav';
  } else if (isNew4 && _knownWordWavs.contains(clean)) {
    filename = 'reply_default.wav';
  } else if (_knownWordWavs.contains(clean)) {
    filename = '$clean.wav';
  } else {
    final lower = text.toLowerCase();
    if (lower.contains('sun') || lower.contains('太阳')) {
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
  }
  return '$defaultApiBaseUrl/static/audio/$charId/$filename';
}

void stopWordImpl() {
  La3dBridge.stopAudio();
  try {
    _activeAudio?.pause();
  } catch (_) {}
  _activeAudio = null;
}

bool startBgmImpl(String mode, String lessonId, {bool muted = false}) =>
    La3dBridge.startBgm(mode, lessonId, muted);

void stopBgmImpl() => La3dBridge.stopBgm();

void setBgmMutedImpl(bool muted) => La3dBridge.setBgmMuted(muted);

void speakWordImpl(
  String word, {
  String characterId = 'milo',
  String? audioUrl,
  double rate = 1.0,
  void Function()? onEnded,
}) {
  _logBrowserVoicesOnce();
  final resolvedUrl = (audioUrl != null && audioUrl.isNotEmpty)
      ? audioUrl
      : _resolveBackendAudioUrl(word, characterId);
  if (La3dBridge.isAvailable) {
    _activeAudio?.pause();
    _activeAudio = null;
    final ok = La3dBridge.speak(
      resolvedUrl,
      characterId,
      LipSync.clipForAudioFile(resolvedUrl),
      LipSync.onsetMsFor(characterId, resolvedUrl),
      rate: rate,
      onEnded: onEnded,
    );
    if (ok) {
      return;
    }
  }
  try {
    _activeAudio?.pause();
    final audio = _HtmlAudio(resolvedUrl);
    audio.playbackRate = rate;
    if (onEnded != null) {
      var fired = false;
      void finish() {
        if (fired) return;
        fired = true;
        onEnded();
      }

      audio.addEventListener('ended', finish.toJS);
      audio.addEventListener('error', finish.toJS);
    }
    _activeAudio = audio;
    audio.play();
  } catch (_) {
    onEnded?.call();
  }
}
