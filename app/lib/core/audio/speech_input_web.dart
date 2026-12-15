import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';

import 'speech_input_service.dart';

@JS('eval')
external JSAny? _jsEval(JSString code);

@JS('Audio')
external JSObject _createAudio(JSString src);

extension type _JsAudio._(JSObject _) implements JSObject {
  external JSPromise<JSAny?> play();
}

bool _isCapturing = false;
String _latestTranscript = '';
String _latestReplayUrl = '';
String _latestBase64 = '';
bool _speechSupported = false;

Future<bool> startSpeechCaptureImpl() async {
  _latestTranscript = '';
  _latestReplayUrl = '';
  _latestBase64 = '';
  _isCapturing = false;

  try {
    // Request mic permission via getUserMedia and attach MediaRecorder + SpeechRecognition in JS.
    final okPromise = _jsEval('''
      (() => {
        window.__laAsr = window.__laAsr || {};
        const st = window.__laAsr;
        st.transcript = '';
        st.replayUrl = '';
        st.base64 = '';
        st.chunks = [];
        st.rec = null;
        st.mr = null;
        st.stream = null;
        st.supported = !!(window.SpeechRecognition || window.webkitSpeechRecognition);
        if (!navigator.mediaDevices || !navigator.mediaDevices.getUserMedia) {
          return Promise.resolve(false);
        }
        return navigator.mediaDevices.getUserMedia({ audio: true }).then((stream) => {
          st.stream = stream;
          try {
            const mr = new MediaRecorder(stream);
            st.mr = mr;
            mr.ondataavailable = (e) => { if (e.data && e.data.size > 0) st.chunks.push(e.data); };
            mr.start();
          } catch (e) {}
          const SR = window.SpeechRecognition || window.webkitSpeechRecognition;
          if (SR) {
            try {
              const r = new SR();
              r.lang = 'en-US';
              r.interimResults = true;
              r.maxAlternatives = 1;
              r.onresult = (ev) => {
                let text = '';
                for (let i = 0; i < ev.results.length; i++) {
                  text += ev.results[i][0].transcript + ' ';
                }
                st.transcript = text.trim();
              };
              r.onerror = () => {};
              st.rec = r;
              r.start();
            } catch (e) {}
          }
          return true;
        }).catch(() => false);
      })()
    '''.toJS);
    if (okPromise == null) {
      return false;
    }
    final res = await (okPromise as JSPromise<JSBoolean>).toDart;
    _isCapturing = res.toDart;
    final sup = _jsEval('(window.__laAsr && window.__laAsr.supported) || false'.toJS);
    _speechSupported = (sup as JSBoolean?)?.toDart ?? false;
    return _isCapturing;
  } catch (_) {
    return false;
  }
}

Future<SpeechCaptureResult> stopSpeechCaptureImpl({required int elapsedMs}) async {
  if (!_isCapturing) {
    return SpeechCaptureResult(
      transcript: '',
      audioBase64: '',
      replayUrl: '',
      durationMs: elapsedMs,
      error: SpeechCaptureError.permissionDenied,
    );
  }
  _isCapturing = false;

  if (elapsedMs < 500) {
    _jsEval('''
      (() => {
        const st = window.__laAsr || {};
        try { if (st.rec) st.rec.stop(); } catch (e) {}
        try { if (st.mr && st.mr.state !== 'inactive') st.mr.stop(); } catch (e) {}
        try { if (st.stream) st.stream.getTracks().forEach(t => t.stop()); } catch (e) {}
      })()
    '''.toJS);
    return SpeechCaptureResult(
      transcript: '',
      audioBase64: '',
      replayUrl: '',
      durationMs: elapsedMs,
      error: SpeechCaptureError.tooShort,
    );
  }

  try {
    final p = _jsEval('''
      new Promise((resolve) => {
        const st = window.__laAsr || {};
        try { if (st.rec) st.rec.stop(); } catch (e) {}
        const finish = () => {
          try { if (st.stream) st.stream.getTracks().forEach(t => t.stop()); } catch (e) {}
          resolve(JSON.stringify({
            transcript: st.transcript || '',
            replayUrl: st.replayUrl || '',
            base64: st.base64 || '',
            supported: !!st.supported
          }));
        };
        if (st.mr && st.mr.state !== 'inactive') {
          st.mr.onstop = () => {
            try {
              const blob = new Blob(st.chunks || [], { type: 'audio/webm' });
              st.replayUrl = URL.createObjectURL(blob);
              const reader = new FileReader();
              reader.onloadend = () => {
                const res = String(reader.result || '');
                const idx = res.indexOf(',');
                st.base64 = idx >= 0 ? res.slice(idx + 1) : res;
                finish();
              };
              reader.readAsDataURL(blob);
            } catch (e) { finish(); }
          };
          try { st.mr.stop(); } catch (e) { finish(); }
          setTimeout(finish, 600);
        } else {
          setTimeout(finish, 300);
        }
      })
    '''.toJS);
    if (p != null) {
      final raw = await (p as JSPromise<JSString>).toDart;
      final map = jsonDecode(raw.toDart) as Map<String, dynamic>;
      _latestTranscript = (map['transcript'] as String? ?? '').trim();
      _latestReplayUrl = (map['replayUrl'] as String? ?? '').trim();
      _latestBase64 = (map['base64'] as String? ?? '').trim();
      _speechSupported = map['supported'] as bool? ?? _speechSupported;
    }
  } catch (_) {}

  final err = _latestTranscript.isNotEmpty
      ? SpeechCaptureError.none
      : (_speechSupported
          ? SpeechCaptureError.emptyResult
          : SpeechCaptureError.emptyResult);

  return SpeechCaptureResult(
    transcript: _latestTranscript,
    audioBase64: _latestBase64,
    replayUrl: _latestReplayUrl,
    durationMs: elapsedMs,
    error: err,
  );
}

void replaySpeechCaptureImpl(String replayUrl) {
  if (replayUrl.trim().isEmpty) return;
  try {
    final a = _JsAudio._(_createAudio(replayUrl.toJS));
    a.play();
  } catch (_) {}
}
