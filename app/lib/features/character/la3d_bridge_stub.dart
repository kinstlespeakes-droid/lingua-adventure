/// Non-web stub: 3D is web-only (model_viewer_plus + web/la3d.js).
class La3dBridge {
  La3dBridge._();

  static bool get isAvailable => false;
  static bool isLoaded(String id) => false;
  static int playTeacherClip(String characterId, String clip) => 0;
  static bool speak(String url, String characterId, String clip, int onsetMs) => false;
  static int playScene(String kind, String clip) => 0;
  static Future<int> measureFps(int ms) async => 60;
  static int memoryMB() => -1;
  static void logFallback(String reason) {}
  static void setSceneTapHandler(void Function(String kind, String target)? handler) {}
}
