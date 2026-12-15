import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/audio/speech_input_service.dart';

/// Shared hold-to-speak button used by both DialoguePage and TalkUnitView (Sprint 8 P0-7).
/// - Pauses teacher audio on press down
/// - Checks parental privacy consent before recording
/// - Shows red recording state + live timer
/// - Rejects < 0.5s holds ("太短啦，按住大声说")
/// - Fills recognized text into the visible input box (never sends blindly or repeats old text)
/// - Keeps replay chip when recognition returns empty ("没听清，再说一次吧")
class HoldToSpeakButton extends StatefulWidget {
  const HoldToSpeakButton({
    super.key,
    required this.canRecordAudio,
    required this.onBeforeRecord,
    required this.onRecognized,
    this.onFallbackAsr,
    this.driver,
    this.minHeight = 56,
    this.idleLabel = '按住说话',
  });

  final bool canRecordAudio;
  final VoidCallback onBeforeRecord;
  final ValueChanged<String> onRecognized;
  final Future<String?> Function(String audioBase64)? onFallbackAsr;
  final SpeechInputDriver? driver;
  final double minHeight;
  final String idleLabel;

  @override
  State<HoldToSpeakButton> createState() => _HoldToSpeakButtonState();
}

class _HoldToSpeakButtonState extends State<HoldToSpeakButton> {
  late final SpeechInputDriver _driver = widget.driver ?? WebSpeechInputDriver();
  bool _isRecording = false;
  bool _isProcessing = false;
  DateTime? _startAt;
  int _elapsedMs = 0;
  Timer? _ticker;
  String? _statusHint;
  String _lastReplayUrl = '';

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _handlePressStart() async {
    if (_isRecording || _isProcessing) return;
    if (!widget.canRecordAudio) {
      setState(() {
        _statusHint = '请先在家长授权中同意语音权限后再录音哦，也可以直接打字或点选~';
      });
      return;
    }

    widget.onBeforeRecord();
    setState(() {
      _isRecording = true;
      _statusHint = null;
      _startAt = DateTime.now();
      _elapsedMs = 0;
    });

    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(milliseconds: 100), (_) {
      if (!mounted || !_isRecording) return;
      setState(() {
        _elapsedMs += 100;
      });
    });

    final ok = await _driver.startRecording();
    if (!ok && mounted && _isRecording) {
      _ticker?.cancel();
      setState(() {
        _isRecording = false;
        _statusHint = '未检测到麦克风或权限未开启，请打字或点选提示卡哦~';
      });
    }
  }

  Future<void> _handlePressEnd() async {
    if (!_isRecording) return;
    _ticker?.cancel();
    final wallElapsed = _startAt != null
        ? DateTime.now().difference(_startAt!).inMilliseconds
        : 0;
    final elapsed = wallElapsed > _elapsedMs ? wallElapsed : _elapsedMs;
    setState(() {
      _isRecording = false;
      _isProcessing = true;
    });

    final res = await _driver.stopRecording(elapsedMs: elapsed);
    if (!mounted) return;

    if (res.error == SpeechCaptureError.tooShort || elapsed < 500) {
      setState(() {
        _isProcessing = false;
        _statusHint = '太短啦，按住大声说';
      });
      return;
    }

    if (res.error == SpeechCaptureError.permissionDenied) {
      setState(() {
        _isProcessing = false;
        _statusHint = '未检测到麦克风或权限未开启，请打字或点选提示卡哦~';
      });
      return;
    }

    var text = res.transcript.trim();
    if (text.isEmpty && res.audioBase64.isNotEmpty && widget.onFallbackAsr != null) {
      try {
        text = (await widget.onFallbackAsr!(res.audioBase64))?.trim() ?? '';
      } catch (_) {}
    }

    if (!mounted) return;
    if (text.isEmpty) {
      setState(() {
        _isProcessing = false;
        _lastReplayUrl = res.replayUrl;
        _statusHint = '没听清，再说一次吧';
      });
      return;
    }

    setState(() {
      _isProcessing = false;
      _lastReplayUrl = res.replayUrl;
      _statusHint = '已识别，确认或修改后点发送';
    });
    widget.onRecognized(text);
  }

  @override
  Widget build(BuildContext context) {
    final bgColor = !widget.canRecordAudio
        ? Colors.grey.shade400
        : (_isRecording ? const Color(0xFFE53935) : const Color(0xFFFF7043));

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Listener(
          onPointerDown: (_) => _handlePressStart(),
          onPointerUp: (_) => _handlePressEnd(),
          onPointerCancel: (_) => _handlePressEnd(),
          child: Semantics(
            button: true,
            label: widget.idleLabel,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 120),
              constraints: BoxConstraints(minHeight: widget.minHeight),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              decoration: BoxDecoration(
                color: bgColor,
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: bgColor.withValues(alpha: 0.35),
                    blurRadius: _isRecording ? 14 : 6,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    _isRecording
                        ? Icons.graphic_eq_rounded
                        : Icons.mic_rounded,
                    color: Colors.white,
                    size: 24,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    _isRecording
                        ? '松开识别 (${(_elapsedMs / 1000).toStringAsFixed(1)}s)'
                        : (_isProcessing ? '正在识别...' : widget.idleLabel),
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (_statusHint != null) ...[
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Text(
                  _statusHint!,
                  key: const Key('hold_to_speak_hint'),
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFFD84315),
                  ),
                ),
              ),
              if (_lastReplayUrl.isNotEmpty)
                TextButton.icon(
                  key: const Key('hold_to_speak_replay'),
                  onPressed: () => _driver.replay(_lastReplayUrl),
                  icon: const Icon(Icons.volume_up_rounded, size: 18),
                  label: const Text('回放录音'),
                ),
            ],
          ),
        ],
      ],
    );
  }
}
