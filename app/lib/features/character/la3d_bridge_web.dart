import 'dart:js_interop';

@JS('la3d')
external _La3d? get _la3d;

extension type _La3d._(JSObject _) implements JSObject {
  external JSBoolean isLoaded(JSString id);
  external JSNumber playTeacherClip(JSString characterId, JSString clip);
  external JSBoolean speak(
    JSString url,
    JSString characterId,
    JSString clip,
    JSNumber onsetMs, [
    JSNumber? rate,
    JSFunction? onEnded,
  ]);
  external void stopAudio();
  external JSBoolean startBgm(JSString mode, JSString lessonId, JSBoolean muted);
  external void stopBgm();
  external void setBgmMuted(JSBoolean muted);
  external JSNumber playScene(JSString kind, JSString clip);
  external JSPromise<JSNumber> measureFps(JSNumber ms);
  external JSNumber memoryMB();
  external void logFallback(JSString reason);
  external set sceneTapHandler(JSFunction? handler);
}

/// Web bridge to web/la3d.js, which drives the <model-viewer> elements.
class La3dBridge {
  La3dBridge._();

  static bool get isAvailable => _la3d != null;

  static bool isLoaded(String id) {
    try {
      return _la3d?.isLoaded(id.toJS).toDart ?? false;
    } catch (_) {
      return false;
    }
  }

  static int playTeacherClip(String characterId, String clip) {
    try {
      return _la3d?.playTeacherClip(characterId.toJS, clip.toJS).toDartInt ?? 0;
    } catch (_) {
      return 0;
    }
  }

  static void stopAudio() {
    try {
      _la3d?.stopAudio();
    } catch (_) {}
  }

  static bool startBgm(String mode, String lessonId, bool muted) {
    try {
      return _la3d?.startBgm(mode.toJS, lessonId.toJS, muted.toJS).toDart ?? false;
    } catch (_) {
      return false;
    }
  }

  static void stopBgm() {
    try {
      _la3d?.stopBgm();
    } catch (_) {}
  }

  static void setBgmMuted(bool muted) {
    try {
      _la3d?.setBgmMuted(muted.toJS);
    } catch (_) {}
  }

  static bool speak(
    String url,
    String characterId,
    String clip,
    int onsetMs, {
    double rate = 1.0,
    void Function()? onEnded,
  }) {
    final api = _la3d;
    if (api == null) {
      return false;
    }
    try {
      return api
          .speak(
            url.toJS,
            characterId.toJS,
            clip.toJS,
            onsetMs.toJS,
            rate.toJS,
            onEnded?.toJS,
          )
          .toDart;
    } catch (_) {
      return false;
    }
  }

  static int playScene(String kind, String clip) {
    try {
      return _la3d?.playScene(kind.toJS, clip.toJS).toDartInt ?? 0;
    } catch (_) {
      return 0;
    }
  }

  static Future<int> measureFps(int ms) async {
    final api = _la3d;
    if (api == null) {
      return 60;
    }
    try {
      final v = await api.measureFps(ms.toJS).toDart;
      return v.toDartInt;
    } catch (_) {
      return 60;
    }
  }

  static int memoryMB() {
    try {
      return _la3d?.memoryMB().toDartInt ?? -1;
    } catch (_) {
      return -1;
    }
  }

  static void logFallback(String reason) {
    try {
      _la3d?.logFallback(reason.toJS);
    } catch (_) {}
  }

  static void setSceneTapHandler(void Function(String kind, String target)? handler) {
    final api = _la3d;
    if (api == null) {
      return;
    }
    api.sceneTapHandler = handler == null
        ? null
        : ((JSString kind, JSString target) => handler(kind.toDart, target.toDart)).toJS;
  }
}
