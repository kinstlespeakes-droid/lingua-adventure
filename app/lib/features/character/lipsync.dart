/// Hard-coded lip-sync table (Sprint 5).
///
/// Mouth movement only follows the pre-recorded backend wav files under
/// `server/static/audio/<character>/` — the same files used by the free voice
/// preview. No Web Speech, no on-the-fly TTS visemes.
class LipSync {
  LipSync._();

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

  /// Clip to play for a given wav file name or URL.
  static String clipForAudioFile(String fileOrUrl) {
    return wordClips[_stem(fileOrUrl)] ?? genericClip;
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
