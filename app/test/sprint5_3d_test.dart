import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lingua_adventure_app/features/character/character_3d_view.dart';
import 'package:lingua_adventure_app/features/character/character_avatar.dart';
import 'package:lingua_adventure_app/features/character/character_provider.dart';
import 'package:lingua_adventure_app/features/character/lipsync.dart';
import 'package:lingua_adventure_app/features/star_zone/scene_3d_view.dart';
import 'package:material_ui/material_ui.dart';

class GlbFile {
  GlbFile(this.json, this.bin, this.bytes);
  final Map<String, dynamic> json;
  final Uint8List bin;
  final int bytes;

  int get triangles {
    var t = 0;
    for (final m in (json['meshes'] as List)) {
      for (final p in (m['primitives'] as List)) {
        final idx = p['indices'];
        if (idx != null) {
          t += ((json['accessors'] as List)[idx as int]['count'] as int) ~/ 3;
        }
      }
    }
    return t;
  }

  List<String> get jointNames {
    final nodes = json['nodes'] as List;
    return [
      for (final s in (json['skins'] as List? ?? const []))
        for (final j in (s['joints'] as List)) nodes[j as int]['name'] as String,
    ];
  }

  List<String> get nodeNames => [for (final n in (json['nodes'] as List)) n['name'] as String];

  Map<String, double> get animations {
    final acc = json['accessors'] as List;
    final out = <String, double>{};
    for (final a in (json['animations'] as List? ?? const [])) {
      var mx = 0.0;
      for (final s in (a['samplers'] as List)) {
        final m = (acc[s['input'] as int]['max'] as List).first as num;
        if (m > mx) mx = m.toDouble();
      }
      out[a['name'] as String] = mx;
    }
    return out;
  }

  List<String> get materialNames => [for (final m in (json['materials'] as List? ?? const [])) m['name'] as String];

  /// (width, height) of every embedded image.
  List<List<int>> get imageSizes {
    final out = <List<int>>[];
    for (final img in (json['images'] as List? ?? const [])) {
      final bv = (json['bufferViews'] as List)[img['bufferView'] as int];
      final off = (bv['byteOffset'] as int?) ?? 0;
      final raw = bin.sublist(off, off + (bv['byteLength'] as int));
      if (raw[0] == 0xFF && raw[1] == 0xD8) {
        var i = 2;
        while (i + 9 < raw.length) {
          if (raw[i] != 0xFF) {
            i++;
            continue;
          }
          final marker = raw[i + 1];
          final len = (raw[i + 2] << 8) | raw[i + 3];
          if (marker == 0xC0 || marker == 0xC1 || marker == 0xC2) {
            out.add([(raw[i + 7] << 8) | raw[i + 8], (raw[i + 5] << 8) | raw[i + 6]]);
            break;
          }
          i += 2 + len;
        }
      } else if (raw[0] == 0x89 && raw[1] == 0x50) {
        final bd = ByteData.sublistView(raw);
        out.add([bd.getUint32(16), bd.getUint32(20)]);
      }
    }
    return out;
  }
}

GlbFile readGlb(String path) {
  final data = File(path).readAsBytesSync();
  final bd = ByteData.sublistView(data);
  expect(String.fromCharCodes(data.sublist(0, 4)), 'glTF', reason: '$path magic');
  final length = bd.getUint32(8, Endian.little);
  var off = 12;
  Map<String, dynamic>? doc;
  var bin = Uint8List(0);
  while (off < length) {
    final clen = bd.getUint32(off, Endian.little);
    final type = bd.getUint32(off + 4, Endian.little);
    final chunk = data.sublist(off + 8, off + 8 + clen);
    if (type == 0x4E4F534A) {
      doc = jsonDecode(utf8.decode(chunk)) as Map<String, dynamic>;
    } else if (type == 0x004E4942) {
      bin = chunk;
    }
    off += 8 + clen;
  }
  return GlbFile(doc!, bin, data.length);
}

const teacherClips = [
  'idle',
  'talk',
  'talk_sun',
  'talk_morning',
  'talk_milk',
  'talk_brush',
  'happy',
  'encourage',
  'correct',
];
const requiredBones = ['head', 'body', 'arm_L', 'arm_R', 'jaw', 'eye_L', 'eye_R'];

void main() {
  group('3D model files (load test: present, valid glb, within budget)', () {
    test('6 teacher glbs exist, are rigged, animated and within size/triangle/texture budget', () {
      var total = 0;
      for (final id in CharacterId.values) {
        final path = teacherModelAsset(id);
        expect(File(path).existsSync(), isTrue, reason: '$path missing');
        final glb = readGlb(path);
        total += glb.bytes;
        expect(glb.bytes, lessThanOrEqualTo(3 * 1024 * 1024), reason: '$id > 3MB');
        expect(glb.triangles, inInclusiveRange(8000, 15000), reason: '$id triangles');
        expect(glb.jointNames, containsAll(requiredBones), reason: '$id bones');
        expect(glb.animations.keys, containsAll(teacherClips), reason: '$id clips');
        final idle = glb.animations['idle']!;
        expect(idle, inInclusiveRange(2.0, 3.0), reason: '$id idle length');
        for (final c in ['happy', 'encourage', 'correct']) {
          expect(glb.animations[c]!, inInclusiveRange(1.0, 1.5), reason: '$id $c length');
        }
        expect(glb.imageSizes, [
          [1024, 1024],
        ], reason: '$id must use exactly one 1024x1024 texture');
      }
      expect(total, lessThanOrEqualTo(18 * 1024 * 1024));
    });

    test('castle and Poppy scenes contain the tap targets and clips', () {
      final castle = readGlb(sceneModelAsset(SceneKind.castle));
      expect(castle.animations.keys, containsAll(['idle', ...kCastleTapClips.values]));
      for (final m in ['tap_wall', 'tap_tower', 'tap_flag', 'tap_door', 'tap_sun']) {
        expect(castle.materialNames, contains(m));
      }
      expect(castle.animations['drop_wall']!, closeTo(0.8, 0.05));
      expect(castle.animations['door_open']!, closeTo(1.0, 0.05));

      final poppy = readGlb(sceneModelAsset(SceneKind.pet));
      expect(poppy.animations.keys, containsAll(['idle', 'feed', 'spin', 'look']));
      expect(poppy.animations['feed']!, closeTo(1.2, 0.05));
      expect(poppy.materialNames.where((m) => m.startsWith('tap_poppy')), isNotEmpty);
      expect(poppy.nodeNames, containsAll(['food_bowl', 'toy_teddy', 'toy_ball', 'nest_bed']));
    });

    test('assets are bundled and the web page loads model-viewer + la3d bridge', () {
      final pubspec = File('pubspec.yaml').readAsStringSync();
      expect(pubspec, contains('assets/models/characters/'));
      expect(pubspec, contains('assets/models/scenes/'));
      final html = File('web/index.html').readAsStringSync();
      expect(html, contains('assets/packages/model_viewer_plus/assets/model-viewer.min.js'));
      expect(html, contains('la3d.js'));
    });
  });

  group('Lip-sync mapping (hard-coded, wav driven)', () {
    test('each word wav maps to its own viseme clip; replies use the generic talk loop', () {
      expect(LipSync.clipForAudioFile('sun.wav'), 'talk_sun');
      expect(LipSync.clipForAudioFile('morning.wav'), 'talk_morning');
      expect(LipSync.clipForAudioFile('milk.wav'), 'talk_milk');
      expect(LipSync.clipForAudioFile('brush.wav'), 'talk_brush');
      expect(
        LipSync.clipForAudioFile('http://localhost:8080/static/audio/bruno/sun.wav'),
        'talk_sun',
      );
      expect(LipSync.clipForAudioFile('reply_sun.wav'), LipSync.genericClip);
      expect(LipSync.clipForAudioFile('reply_default.wav'), 'talk');
      expect(LipSync.wordVisemes['sun'], '圆唇 + 张嘴');
      expect(LipSync.wordVisemes['morning'], '先闭唇 m，再张开');
      expect(LipSync.wordVisemes['milk'], '舌尖顶 + 闭合');
      expect(LipSync.wordVisemes['brush'], '圆唇 + 咬舌');
    });

    test('onset table covers all 6 teachers x 4 words; replies start immediately', () {
      for (final id in CharacterId.values) {
        for (final w in LipSync.wordClips.keys) {
          final onset = LipSync.onsetMsFor(id.name, '$w.wav');
          expect(onset, inInclusiveRange(100, 300), reason: '${id.name}/$w');
        }
        expect(LipSync.onsetMsFor(id.name, 'reply_default.wav'), 0);
      }
    });

    test('every viseme clip in the mapping exists in every teacher model', () {
      for (final id in CharacterId.values) {
        final clips = readGlb(teacherModelAsset(id)).animations.keys;
        expect(clips, containsAll([...LipSync.wordClips.values, LipSync.genericClip]));
      }
    });
  });

  group('Character3DView', () {
    testWidgets('shows spinner + teacher name while loading, never blank, then the 3D viewer',
        (tester) async {
      var loaded = false;
      final specs = <TeacherViewerSpec>[];
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            teacher3DSettingsProvider.overrideWith(
              (ref) => Teacher3DSettingsNotifier(() async => 60, enabled: true),
            ),
            teacherViewerBuilderProvider.overrideWithValue((spec) {
              specs.add(spec);
              return Container(key: const Key('fake_3d_viewer'), color: Colors.amber);
            }),
            teacherLoadedProbeProvider.overrideWithValue((id) => loaded),
          ],
          child: const MaterialApp(
            home: Scaffold(body: Center(child: Character3DView(character: CharacterId.bruno, size: 120))),
          ),
        ),
      );
      expect(find.byKey(const Key('teacher3d_loading_bruno')), findsOneWidget);
      expect(find.text('Bruno'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(specs.last.src, 'assets/assets/models/characters/bruno.glb');
      expect(specs.last.viewerId, startsWith('la-teacher-bruno-'));

      loaded = true;
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.byKey(const Key('teacher3d_loading_bruno')), findsNothing);
      expect(find.byKey(const Key('fake_3d_viewer')), findsOneWidget);
      expect(find.byType(CharacterAvatar), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('falls back to the 2D avatar when measured fps < 20 and logs the reason',
        (tester) async {
      final container = ProviderContainer(
        overrides: [
          fpsProbeProvider.overrideWithValue(() async => 12),
          teacherViewerBuilderProvider.overrideWithValue(
            (spec) => Container(key: const Key('fake_3d_viewer')),
          ),
          teacherLoadedProbeProvider.overrideWithValue((id) => true),
          teacher3DSettingsProvider.overrideWith(
            (ref) => Teacher3DSettingsNotifier(ref.watch(fpsProbeProvider), enabled: true),
          ),
        ],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: Scaffold(body: Character3DView(character: CharacterId.mia, size: 100)),
          ),
        ),
      );
      expect(find.byKey(const Key('fake_3d_viewer')), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 150)); // loaded -> fps probe runs
      await tester.pump();
      final s = container.read(teacher3DSettingsProvider);
      expect(s.enabled, isFalse);
      expect(s.measuredFps, 12);
      expect(s.fallbackReason, contains('fps=12'));
      expect(find.byType(CharacterAvatar), findsOneWidget);
      expect(find.byKey(const Key('fake_3d_viewer')), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('keeps 3D when fps is healthy', (tester) async {
      final container = ProviderContainer(
        overrides: [
          teacherViewerBuilderProvider.overrideWithValue(
            (spec) => Container(key: const Key('fake_3d_viewer')),
          ),
          teacherLoadedProbeProvider.overrideWithValue((id) => true),
          teacher3DSettingsProvider.overrideWith(
            (ref) => Teacher3DSettingsNotifier(() async => 58, enabled: true),
          ),
        ],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: Scaffold(body: Character3DView(character: CharacterId.ollie))),
        ),
      );
      await tester.pump(const Duration(milliseconds: 150));
      await tester.pump();
      expect(container.read(teacher3DSettingsProvider).enabled, isTrue);
      expect(find.byKey(const Key('fake_3d_viewer')), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    test('fallback threshold is 20 fps', () {
      expect(shouldFallbackTo2D(19), isTrue);
      expect(shouldFallbackTo2D(20), isFalse);
      expect(shouldFallbackTo2D(60), isFalse);
    });

    testWidgets('non-web default renders the 2D avatar (instant switch-back path)', (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(home: Scaffold(body: Character3DView(character: CharacterId.luna))),
        ),
      );
      expect(find.byType(CharacterAvatar), findsOneWidget);
    });
  });
}
