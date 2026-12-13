/// Hard-coded & Phoneme-driven lip-sync table (Sprint 5 + Sprint 6).
///
/// Mouth movement only follows the pre-recorded backend wav files under
/// `server/static/audio/<character>/` — the same files used by the free voice
/// preview. No Web Speech, no on-the-fly TTS visemes.
class VisemeStep {
  const VisemeStep({
    required this.phoneme,
    required this.visemeId,
    required this.mouthShape,
    required this.clipName,
  });

  final String phoneme;
  final String visemeId;
  final String mouthShape;
  final String clipName;
}

class LipSync {
  LipSync._();

  /// 12 base phoneme -> viseme mappings (Section 6.1).
  static const Map<String, VisemeStep> baseVisemes = {
    '/a/': VisemeStep(phoneme: '/a/', visemeId: 'v_a', mouthShape: '张嘴', clipName: 'talk_sun'),
    '/o/': VisemeStep(phoneme: '/o/', visemeId: 'v_o', mouthShape: '圆唇', clipName: 'talk_sun'),
    '/m/': VisemeStep(phoneme: '/m/', visemeId: 'v_m', mouthShape: '闭唇', clipName: 'talk_morning'),
    '/s/': VisemeStep(phoneme: '/s/', visemeId: 'v_s', mouthShape: '咬舌/齿音', clipName: 'talk_brush'),
    '/i/': VisemeStep(phoneme: '/i/', visemeId: 'v_i', mouthShape: '咧嘴', clipName: 'talk_milk'),
    '/u/': VisemeStep(phoneme: '/u/', visemeId: 'v_u', mouthShape: '嘟嘴', clipName: 'talk_brush'),
    '/e/': VisemeStep(phoneme: '/e/', visemeId: 'v_e', mouthShape: '半张', clipName: 'talk'),
    '/f/': VisemeStep(phoneme: '/f/', visemeId: 'v_f', mouthShape: '轻咬下唇', clipName: 'talk_brush'),
    '/l/': VisemeStep(phoneme: '/l/', visemeId: 'v_l', mouthShape: '舌尖上顶', clipName: 'talk_milk'),
    '/r/': VisemeStep(phoneme: '/r/', visemeId: 'v_r', mouthShape: '微圆翘舌', clipName: 'talk_morning'),
    '/k/': VisemeStep(phoneme: '/k/', visemeId: 'v_k', mouthShape: '后舌轻开', clipName: 'talk_milk'),
    '/n/': VisemeStep(phoneme: '/n/', visemeId: 'v_n', mouthShape: '鼻音轻闭', clipName: 'talk_morning'),
  };

  /// Splits any English word into a sequence of phoneme -> viseme steps (covers all 96 L1 words).
  static List<VisemeStep> phonemeVisemeSequence(String word) {
    final clean = word.toLowerCase().replaceAll(RegExp(r'[^a-z]'), '');
    if (clean.isEmpty) {
      return [baseVisemes['/a/']!];
    }
    final out = <VisemeStep>[];
    for (var i = 0; i < clean.length; i++) {
      final ch = clean[i];
      String ph;
      switch (ch) {
        case 'a':
          ph = '/a/';
          break;
        case 'o':
          ph = '/o/';
          break;
        case 'm':
        case 'b':
        case 'p':
          ph = '/m/';
          break;
        case 's':
        case 'z':
        case 'c':
          ph = '/s/';
          break;
        case 'i':
        case 'y':
          ph = '/i/';
          break;
        case 'u':
        case 'w':
          ph = '/u/';
          break;
        case 'e':
          ph = '/e/';
          break;
        case 'f':
        case 'v':
          ph = '/f/';
          break;
        case 'l':
          ph = '/l/';
          break;
        case 'r':
          ph = '/r/';
          break;
        case 'k':
        case 'g':
        case 'q':
          ph = '/k/';
          break;
        default:
          ph = '/n/';
          break;
      }
      final step = baseVisemes[ph]!;
      if (out.isEmpty || out.last.phoneme != step.phoneme) {
        out.add(step);
      }
    }
    return out;
  }

  /// Word wav -> baked viseme clip inside every teacher .glb.
  static const Map<String, String> wordClips = {
    'sun': 'talk_sun', // 圆唇 + 张嘴（偏圆的 "啊"）
    'morning': 'talk_morning', // 先闭唇 m，再张开 or
    'milk': 'talk_milk', // m -> i（咧开）-> lk（舌尖上顶并闭合）
    'brush': 'talk_brush', // br（圆唇）-> u -> sh（咬舌）
  };

  /// Human-readable viseme design per word (mirrors tools/blender/build_models.py).
  static const Map<String, String> wordVisemes = {
    'sun': '圆唇 + 张嘴',
    'morning': '先闭唇 m，再张开',
    'milk': '舌尖顶 + 闭合',
    'brush': '圆唇 + 咬舌',
  };

  /// Generic open/close loop used for reply_*.wav (never a frozen mouth).
  static const String genericClip = 'talk';

  /// Speech onset (ms) inside each word wav, measured from the audio files
  /// (10 ms window, peak-relative threshold 0.08). The viseme clips are authored
  /// with speech starting at 200 ms; la3d.js shifts by (onset - 200).
  static const Map<String, Map<String, int>> speechOnsetMs = {
    'milo': {'sun': 130, 'morning': 120, 'milk': 120, 'brush': 170},
    'luna': {'sun': 220, 'morning': 200, 'milk': 200, 'brush': 210},
    'bruno': {'sun': 250, 'morning': 240, 'milk': 230, 'brush': 240},
    'ruby': {'sun': 200, 'morning': 200, 'milk': 180, 'brush': 190},
    'ollie': {'sun': 250, 'morning': 190, 'milk': 200, 'brush': 200},
    'mia': {'sun': 230, 'morning': 210, 'milk': 210, 'brush': 220},
  };

  static String _stem(String fileOrUrl) {
    final last = fileOrUrl.split('/').last.split('?').first.toLowerCase();
    return last.endsWith('.wav') ? last.substring(0, last.length - 4) : last;
  }

  /// Clip to play for a given wav file name or URL (falls back to phoneme-derived primary viseme).
  static String clipForAudioFile(String fileOrUrl) {
    final stem = _stem(fileOrUrl);
    if (wordClips.containsKey(stem)) {
      return wordClips[stem]!;
    }
    if (stem.isNotEmpty && !stem.startsWith('reply_')) {
      return phonemeVisemeSequence(stem).first.clipName;
    }
    return genericClip;
  }

  /// Measured speech onset for (character, wav); 0 means "start immediately".
  static int onsetMsFor(String characterId, String fileOrUrl) {
    final stem = _stem(fileOrUrl);
    if (!wordClips.containsKey(stem)) {
      return 0;
    }
    return speechOnsetMs[characterId]?[stem] ?? 200;
  }
}
