void speakWordImpl(
  String word, {
  String characterId = 'milo',
  String? audioUrl,
  double rate = 1.0,
  void Function()? onEnded,
}) {
  // No-op on non-web platforms.
}

void stopWordImpl() {}

bool startBgmImpl(String mode, String lessonId, {bool muted = false}) => false;

void stopBgmImpl() {}

void setBgmMutedImpl(bool muted) {}
