import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:model_viewer_plus/model_viewer_plus.dart';

import 'character_avatar.dart';
import 'character_provider.dart';
import 'la3d_bridge.dart';

/// Frame-rate floor below which every 3D view falls back to the 2D CustomPainter avatar.
const int kMinFpsFor3D = 20;

/// Max time a 3D teacher may stay unloaded before that view falls back to 2D.
const Duration kTeacherLoadTimeout = Duration(seconds: 8);

/// Path of a teacher model inside the Flutter asset bundle.
String teacherModelAsset(CharacterId id) => 'assets/models/characters/${id.name}.glb';

/// URL the browser fetches for a bundled asset (Flutter web serves assets under `assets/`).
String webAssetUrl(String assetPath) => 'assets/$assetPath';

bool shouldFallbackTo2D(int fps) => fps < kMinFpsFor3D;

enum TeacherFraming { head, full }

class Teacher3DSettings {
  const Teacher3DSettings({required this.enabled, this.fallbackReason, this.measuredFps});

  final bool enabled;
  final String? fallbackReason;
  final int? measuredFps;
}

typedef FpsProbe = Future<int> Function();

final fpsProbeProvider = Provider<FpsProbe>((ref) => () => La3dBridge.measureFps(2000));

bool _default3DEnabled() {
  if (!kIsWeb) {
    return false; // model_viewer_plus 3D is wired for Flutter Web only
  }
  return !Uri.base.queryParameters.containsKey('force2d');
}

class Teacher3DSettingsNotifier extends StateNotifier<Teacher3DSettings> {
  Teacher3DSettingsNotifier(this._probe, {bool? enabled})
      : super(Teacher3DSettings(enabled: enabled ?? _default3DEnabled()));

  final FpsProbe _probe;
  bool _probed = false;

  /// Measures real frame rate once while a 3D teacher is on screen; below 20 fps
  /// every 3D view switches to the 2D avatar and a log line is written.
  Future<void> probeOnce() async {
    if (_probed || !state.enabled) {
      return;
    }
    _probed = true;
    final fps = await _probe();
    if (!mounted) {
      return;
    }
    if (shouldFallbackTo2D(fps)) {
      final reason = 'fps=$fps < $kMinFpsFor3D';
      debugPrint('[3D] fallback to 2D: $reason');
      La3dBridge.logFallback(reason);
      state = Teacher3DSettings(enabled: false, fallbackReason: reason, measuredFps: fps);
    } else {
      state = Teacher3DSettings(enabled: true, measuredFps: fps);
    }
  }

  void forceFallback(String reason) {
    debugPrint('[3D] fallback to 2D: $reason');
    La3dBridge.logFallback(reason);
    state = Teacher3DSettings(enabled: false, fallbackReason: reason, measuredFps: state.measuredFps);
  }
}

final teacher3DSettingsProvider =
    StateNotifierProvider<Teacher3DSettingsNotifier, Teacher3DSettings>((ref) {
  return Teacher3DSettingsNotifier(ref.watch(fpsProbeProvider));
});

/// Builds the actual 3D viewer element (overridable in tests).
typedef TeacherViewerBuilder = Widget Function(TeacherViewerSpec spec);

class TeacherViewerSpec {
  const TeacherViewerSpec({
    required this.viewerId,
    required this.src,
    required this.framing,
    required this.background,
  });

  final String viewerId;
  final String src;
  final TeacherFraming framing;
  final Color background;
}

Widget defaultTeacherViewer(TeacherViewerSpec spec) {
  final head = spec.framing == TeacherFraming.head;
  return ModelViewer(
    key: ValueKey(spec.viewerId),
    id: spec.viewerId,
    src: spec.src,
    alt: '3D teacher',
    animationName: 'idle',
    autoPlay: true,
    cameraControls: false,
    disableZoom: true,
    disablePan: true,
    disableTap: true,
    interactionPrompt: InteractionPrompt.none,
    loading: Loading.eager,
    cameraOrbit: head ? '0deg 84deg 3.1m' : '0deg 80deg 5.2m',
    cameraTarget: head ? '0m 1.55m 0m' : '0m 1.2m 0m',
    fieldOfView: '30deg',
    shadowIntensity: head ? 0 : 0.6,
    exposure: 1.05,
    backgroundColor: spec.background,
    debugLogging: false,
  );
}

final teacherViewerBuilderProvider = Provider<TeacherViewerBuilder>((ref) => defaultTeacherViewer);

/// Reports whether the viewer with this id finished loading its glb (overridable in tests).
final teacherLoadedProbeProvider = Provider<bool Function(String id)>((ref) => La3dBridge.isLoaded);

int _viewerSeq = 0;

/// 3D animated teacher (replaces the 2D CustomPainter [CharacterAvatar] at every call site).
///
/// Falls back to the 2D avatar on non-web platforms, when `?force2d` is set, when the
/// measured frame rate is below 20 fps, or when the model fails to load in time.
class Character3DView extends ConsumerStatefulWidget {
  const Character3DView({
    super.key,
    required this.character,
    this.mood = CharacterMood.happy,
    this.size = 56,
    this.framing = TeacherFraming.head,
  });

  final CharacterId character;
  final CharacterMood mood;
  final double size;
  final TeacherFraming framing;

  @override
  ConsumerState<Character3DView> createState() => _Character3DViewState();
}

class _Character3DViewState extends ConsumerState<Character3DView> {
  late String _viewerId;
  bool _loaded = false;
  bool _failed = false;
  Timer? _poll;
  DateTime _started = DateTime.now();

  @override
  void initState() {
    super.initState();
    _newViewer();
  }

  void _newViewer() {
    _viewerId = 'la-teacher-${widget.character.name}-${_viewerSeq++}';
    _loaded = false;
    _failed = false;
    _started = DateTime.now();
    _poll?.cancel();
    _poll = Timer.periodic(const Duration(milliseconds: 100), (_) => _checkLoaded());
  }

  void _checkLoaded() {
    if (!mounted) {
      return;
    }
    if (!ref.read(teacher3DSettingsProvider).enabled) {
      _poll?.cancel();
      return;
    }
    if (ref.read(teacherLoadedProbeProvider)(_viewerId)) {
      _poll?.cancel();
      setState(() => _loaded = true);
      unawaited(ref.read(teacher3DSettingsProvider.notifier).probeOnce());
      return;
    }
    if (DateTime.now().difference(_started) > kTeacherLoadTimeout) {
      _poll?.cancel();
      debugPrint('[3D] $_viewerId load timeout, showing 2D avatar');
      La3dBridge.logFallback('load timeout $_viewerId');
      setState(() => _failed = true);
    }
  }

  @override
  void didUpdateWidget(covariant Character3DView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.character != widget.character) {
      setState(_newViewer);
    }
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(teacher3DSettingsProvider);
    if (!settings.enabled || _failed) {
      return CharacterAvatar(character: widget.character, mood: widget.mood, size: widget.size);
    }
    final meta = characterRoster[widget.character]!;
    final builder = ref.watch(teacherViewerBuilderProvider);
    final nameSize = (widget.size * 0.15).clamp(9.0, 16.0);
    return Container(
      key: Key('teacher3d_${widget.character.name}'),
      width: widget.size,
      height: widget.size,
      decoration: BoxDecoration(
        color: const Color(0xFFFFF8E1),
        shape: BoxShape.circle,
        border: Border.all(color: meta.accentColor, width: 3),
      ),
      child: ClipOval(
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Decorative: Flutter must not treat the platform view as an opaque hit target,
            // otherwise taps on e.g. the home avatar (-> dialogue page) never reach the InkWell.
            IgnorePointer(
              child: builder(
                TeacherViewerSpec(
                  viewerId: _viewerId,
                  src: webAssetUrl(teacherModelAsset(widget.character)),
                  framing: widget.framing,
                  background: const Color(0xFFFFF8E1),
                ),
              ),
            ),
            if (!_loaded)
              IgnorePointer(
                child: Container(
                  key: Key('teacher3d_loading_${widget.character.name}'),
                  color: const Color(0xFFFFF8E1),
                  alignment: Alignment.center,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: widget.size * 0.32,
                        height: widget.size * 0.32,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: meta.accentColor,
                        ),
                      ),
                      if (widget.size >= 40)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            meta.name,
                            style: TextStyle(
                              fontSize: nameSize,
                              fontWeight: FontWeight.w800,
                              color: meta.accentColor,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
