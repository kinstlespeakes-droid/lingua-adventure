import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:model_viewer_plus/model_viewer_plus.dart';

import '../character/character_3d_view.dart';
import '../character/la3d_bridge.dart';

enum SceneKind { castle, pet }

String sceneModelAsset(SceneKind kind) =>
    kind == SceneKind.castle ? 'assets/models/scenes/castle_scene.glb' : 'assets/models/scenes/poppy.glb';

/// Click targets baked into the scene glb (material name prefix -> clip), see web/la3d.js.
const Map<String, String> kCastleTapClips = {
  'wall': 'drop_wall', // 城墙从天上掉下来，落地弹一下 0.8s
  'tower': 'drop_tower', // 阳光塔楼
  'flag': 'drop_flag', // 农场小旗
  'door': 'door_open', // 城堡大门打开 + 金光 1.0s
  'sun': 'sun_spin', // 太阳转一圈 + 光晕变亮 1.0s
};
const Map<String, String> kPetClips = {
  'poppy': 'look', // 点波比：抬头看你 + 眨眼
  'feed': 'feed', // 读对词喂食：跳一下 + 摇尾巴 + 吃一口 1.2s
  'spin': 'spin', // 开心度 100%：转一圈
};

int _sceneSeq = 0;

/// Tap-reactive 3D scene (no free roaming). Falls back to [fallback] (the Sprint 4 2D scene)
/// on non-web platforms or whenever 3D has been disabled by the fps / load-timeout guard.
class Scene3DView extends ConsumerStatefulWidget {
  const Scene3DView({
    super.key,
    required this.kind,
    required this.fallback,
    this.onTapTarget,
    this.overlay,
  });

  final SceneKind kind;
  final Widget fallback;
  final void Function(String target)? onTapTarget;
  final Widget? overlay;

  @override
  ConsumerState<Scene3DView> createState() => _Scene3DViewState();
}

class _Scene3DViewState extends ConsumerState<Scene3DView> {
  late final String _viewerId = 'la-scene-${widget.kind.name}-${_sceneSeq++}';

  @override
  void initState() {
    super.initState();
    La3dBridge.setSceneTapHandler((kind, target) {
      if (mounted && kind == widget.kind.name) {
        widget.onTapTarget?.call(target);
      }
    });
  }

  @override
  void dispose() {
    La3dBridge.setSceneTapHandler(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = ref.watch(teacher3DSettingsProvider).enabled;
    if (!enabled) {
      return widget.fallback;
    }
    final castle = widget.kind == SceneKind.castle;
    return Stack(
      fit: StackFit.expand,
      children: [
        ModelViewer(
          key: ValueKey(_viewerId),
          id: _viewerId,
          src: webAssetUrl(sceneModelAsset(widget.kind)),
          alt: castle ? '3D castle' : '3D Poppy',
          animationName: 'idle',
          autoPlay: true,
          cameraControls: false,
          disableZoom: true,
          disablePan: true,
          interactionPrompt: InteractionPrompt.none,
          loading: Loading.eager,
          cameraOrbit: castle ? '0deg 76deg 13.5m' : '0deg 62deg 7.2m',
          cameraTarget: castle ? '0m 2.3m 0m' : '0m 0.7m 0.3m',
          fieldOfView: '35deg',
          shadowIntensity: 0.8,
          exposure: 1.05,
          backgroundColor: castle ? const Color(0xFF81D4FA) : const Color(0xFFFFF3E0),
          debugLogging: false,
        ),
        if (widget.overlay != null) widget.overlay!,
      ],
    );
  }
}

/// Plays a one-shot clip on every visible viewer of [kind]; returns how many viewers reacted.
int playSceneClip(SceneKind kind, String clip) => La3dBridge.playScene(kind.name, clip);
