import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/storage/star_ledger_service.dart';
import '../lesson/word_speaker.dart';
import 'character_3d_view.dart';
import 'character_provider.dart';

/// Small speaker "试听" button: plays the teacher's pre-recorded backend wav
/// (same /static/audio/<id>/<word>.wav used after unlocking). Free, no unlock.
class TeacherPreviewButton extends StatelessWidget {
  const TeacherPreviewButton({super.key, required this.meta});

  final CharacterMeta meta;

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      key: Key('preview_voice_${meta.idString}'),
      style: TextButton.styleFrom(
        foregroundColor: meta.accentColor,
        padding: const EdgeInsets.symmetric(horizontal: 8),
      ),
      onPressed: () => WordSpeaker.speak(
        meta.sampleWord,
        characterId: meta.idString,
      ),
      icon: const Icon(Icons.volume_up_rounded, size: 22),
      label: const Text('试听', style: TextStyle(fontSize: 15)),
    );
  }
}

/// 2D fallback avatar (Sprint 1-4 CustomPainter). Sprint 5 replaced every call site with
/// [Character3DView]; this widget is intentionally kept live (not commented out) because it is
/// the automatic low-fps / load-failure / non-web fallback and the instant switch-back path.
/// Vector CustomPainter avatar supporting all 6 teachers (Milo, Luna, Bruno, Ollie, Ruby, Mia) with 3 moods.
class CharacterAvatar extends StatelessWidget {
  const CharacterAvatar({
    super.key,
    required this.character,
    this.mood = CharacterMood.happy,
    this.size = 56,
  });

  final CharacterId character;
  final CharacterMood mood;
  final double size;

  @override
  Widget build(BuildContext context) {
    final meta = characterRoster[character]!;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        border: Border.all(color: meta.accentColor, width: 3),
      ),
      child: ClipOval(
        child: CustomPaint(
          painter: _painterFor(character, mood),
        ),
      ),
    );
  }

  CustomPainter _painterFor(CharacterId id, CharacterMood m) {
    switch (id) {
      case CharacterId.luna:
        return _LunaCatPainter(mood: m);
      case CharacterId.bruno:
        return _BrunoBearPainter(mood: m);
      case CharacterId.ollie:
        return _OllieOwlPainter(mood: m);
      case CharacterId.ruby:
        return _RubyBunnyPainter(mood: m);
      case CharacterId.mia:
        return _MiaPandaPainter(mood: m);
      case CharacterId.milo:
        return _MiloLionPainter(mood: m);
    }
  }
}

/// Teacher switcher pill: Milo / Luna quick toggle + 4 more unlockable teachers picker.
class CharacterToggleSwitch extends ConsumerWidget {
  const CharacterToggleSwitch({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final charState = ref.watch(characterProvider);
    final ledger = ref.watch(starLedgerProvider);
    final testUnlockAll = ref.watch(parentTestUnlockAllProvider);
    final isMilo = charState.selected == CharacterId.milo;
    final isLuna = charState.selected == CharacterId.luna;

    return Container(
      key: const Key('character_toggle_switch'),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFFFB74D), width: 2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildOption(
            key: const Key('switch_milo'),
            label: '🦁 Milo',
            active: isMilo,
            activeColor: const Color(0xFFFF7043),
            onTap: () => ref
                .read(characterProvider.notifier)
                .selectCharacter(CharacterId.milo),
          ),
          const SizedBox(width: 4),
          _buildOption(
            key: const Key('switch_luna'),
            label: '🐱 Luna',
            active: isLuna,
            activeColor: const Color(0xFFAB47BC),
            onTap: () => ref
                .read(characterProvider.notifier)
                .selectCharacter(CharacterId.luna),
          ),
          const SizedBox(width: 4),
          _buildOption(
            key: const Key('switch_more_teachers'),
            label: (!isMilo && !isLuna)
                ? '${charState.meta.emoji} ${charState.meta.name}'
                : '🐾 全部6位',
            active: !isMilo && !isLuna,
            activeColor: charState.meta.accentColor,
            onTap: () => _showAllTeachersDialog(
              context,
              ref,
              ledger.unlockedItems,
              testUnlockAll,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showAllTeachersDialog(
    BuildContext context,
    WidgetRef ref,
    List<String> unlockedItems,
    bool testUnlockAll,
  ) {
    return showDialog<void>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(26),
          ),
          title: const Text(
            '选择你的英语老师',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
          ),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: characterRoster.values.map((meta) {
                final unlocked = isTeacherUsable(
                  meta,
                  unlockedItems,
                  testUnlockAll: testUnlockAll,
                );
                final isPaidTeacher = meta.unlockStars > 0;
                final isCurrent = meta.id == ref.read(characterProvider).selected;
                return ListTile(
                  key: Key('teacher_row_${meta.idString}'),
                  leading: isCurrent
                      ? Character3DView(character: meta.id, size: 48)
                      : CharacterAvatar(character: meta.id, size: 48),
                  title: Text(
                    '${meta.name} ${meta.animalZh} (${meta.personalityZh})',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  subtitle: Text(
                    unlocked
                        ? meta.voiceDesc
                        : '🔒 需要 ${meta.unlockStars} 颗星解锁（去星星专区解锁）',
                    style: const TextStyle(fontSize: 15),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isPaidTeacher)
                        TeacherPreviewButton(meta: meta),
                      unlocked
                          ? const Icon(
                              Icons.check_circle,
                              color: Color(0xFF66BB6A),
                            )
                          : const Icon(Icons.lock, color: Color(0xFF9E9E9E)),
                    ],
                  ),
                  onTap: unlocked
                      ? () {
                          ref
                              .read(characterProvider.notifier)
                              .selectCharacter(meta.id);
                          Navigator.of(ctx).pop();
                        }
                      : null,
                );
              }).toList(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('关闭', style: TextStyle(fontSize: 18)),
            ),
          ],
        );
      },
    );
  }

  Widget _buildOption({
    required Key key,
    required String label,
    required bool active,
    required Color activeColor,
    required VoidCallback onTap,
  }) {
    return InkWell(
      key: key,
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: active ? activeColor : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w900,
            color: active ? Colors.white : const Color(0xFF2D2318),
          ),
        ),
      ),
    );
  }
}

class _MiloLionPainter extends CustomPainter {
  const _MiloLionPainter({required this.mood});

  final CharacterMood mood;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final center = Offset(w * 0.5, h * 0.54);

    // Scalloped lion mane
    final manePaint = Paint()..color = const Color(0xFFFF7043);
    const petalCount = 10;
    for (var i = 0; i < petalCount; i++) {
      final angle = (i * 2 * math.pi) / petalCount;
      final px = center.dx + (w * 0.30) * math.cos(angle);
      final py = center.dy + (h * 0.30) * math.sin(angle);
      canvas.drawCircle(Offset(px, py), w * 0.14, manePaint);
    }
    canvas.drawCircle(center, w * 0.35, manePaint);

    // Round ears
    final earOuter = Paint()..color = const Color(0xFFFFA726);
    final earInner = Paint()..color = const Color(0xFFFFE0B2);
    canvas.drawCircle(Offset(w * 0.25, h * 0.27), w * 0.11, earOuter);
    canvas.drawCircle(Offset(w * 0.75, h * 0.27), w * 0.11, earOuter);
    canvas.drawCircle(Offset(w * 0.25, h * 0.27), w * 0.06, earInner);
    canvas.drawCircle(Offset(w * 0.75, h * 0.27), w * 0.06, earInner);

    // Face & muzzle
    canvas.drawCircle(
      center,
      w * 0.28,
      Paint()..color = const Color(0xFFFFCA28),
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.5, h * 0.64),
        width: w * 0.34,
        height: h * 0.20,
      ),
      Paint()..color = const Color(0xFFFFF8E1),
    );

    _drawMoodEyesAndMouth(canvas, w, h, mood, isLuna: false);
    // Milo red scarf (红围巾)
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.25, h * 0.77, w * 0.50, h * 0.12),
        const Radius.circular(6),
      ),
      Paint()..color = const Color(0xFFE53935),
    );
  }

  @override
  bool shouldRepaint(covariant _MiloLionPainter oldDelegate) =>
      oldDelegate.mood != mood;
}

class _LunaCatPainter extends CustomPainter {
  const _LunaCatPainter({required this.mood});

  final CharacterMood mood;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final center = Offset(w * 0.5, h * 0.56);

    // Soft sky/lavender backdrop
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, h),
      Paint()..color = const Color(0xFFF3E5F5),
    );

    // Rounded cute cat ears
    final earOuter = Paint()..color = const Color(0xFFCE93D8);
    final earInner = Paint()..color = const Color(0xFFF8BBD0);
    final leftEar = Path()
      ..moveTo(w * 0.20, h * 0.44)
      ..quadraticBezierTo(w * 0.18, h * 0.14, w * 0.42, h * 0.28)
      ..close();
    final rightEar = Path()
      ..moveTo(w * 0.80, h * 0.44)
      ..quadraticBezierTo(w * 0.82, h * 0.14, w * 0.58, h * 0.28)
      ..close();
    canvas.drawPath(leftEar, earOuter);
    canvas.drawPath(rightEar, earOuter);

    final leftInner = Path()
      ..moveTo(w * 0.24, h * 0.40)
      ..quadraticBezierTo(w * 0.23, h * 0.21, w * 0.38, h * 0.30)
      ..close();
    final rightInner = Path()
      ..moveTo(w * 0.76, h * 0.40)
      ..quadraticBezierTo(w * 0.77, h * 0.21, w * 0.62, h * 0.30)
      ..close();
    canvas.drawPath(leftInner, earInner);
    canvas.drawPath(rightInner, earInner);

    // Cat head (soft cream-white)
    canvas.drawCircle(
      center,
      w * 0.33,
      Paint()..color = const Color(0xFFFFFDF7),
    );
    canvas.drawCircle(
      center,
      w * 0.33,
      Paint()
        ..color = const Color(0xFFAB47BC)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );

    // Cute forehead stripes
    final stripePaint = Paint()
      ..color = const Color(0xFFBA68C8)
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(w * 0.50, h * 0.26), Offset(w * 0.50, h * 0.34), stripePaint);
    canvas.drawLine(Offset(w * 0.43, h * 0.28), Offset(w * 0.45, h * 0.34), stripePaint);
    canvas.drawLine(Offset(w * 0.57, h * 0.28), Offset(w * 0.55, h * 0.34), stripePaint);

    // Gentle whiskers
    final whiskerPaint = Paint()
      ..color = const Color(0xFF8E24AA)
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(w * 0.18, h * 0.56), Offset(w * 0.32, h * 0.58), whiskerPaint);
    canvas.drawLine(Offset(w * 0.18, h * 0.64), Offset(w * 0.32, h * 0.62), whiskerPaint);
    canvas.drawLine(Offset(w * 0.82, h * 0.56), Offset(w * 0.68, h * 0.58), whiskerPaint);
    canvas.drawLine(Offset(w * 0.82, h * 0.64), Offset(w * 0.68, h * 0.62), whiskerPaint);

    // Rosy cheeks
    final cheekPaint = Paint()..color = const Color(0xFFF48FB1).withValues(alpha: 0.65);
    canvas.drawCircle(Offset(w * 0.31, h * 0.62), w * 0.055, cheekPaint);
    canvas.drawCircle(Offset(w * 0.69, h * 0.62), w * 0.055, cheekPaint);

    _drawMoodEyesAndMouth(canvas, w, h, mood, isLuna: true);
    // Luna purple bow (紫蝴蝶结)
    final bow = Paint()..color = const Color(0xFF9C27B0);
    canvas.drawOval(Rect.fromCenter(center: Offset(w * 0.64, h * 0.24), width: w * 0.12, height: h * 0.08), bow);
    canvas.drawOval(Rect.fromCenter(center: Offset(w * 0.74, h * 0.27), width: w * 0.12, height: h * 0.08), bow);
    canvas.drawCircle(Offset(w * 0.69, h * 0.255), w * 0.035, Paint()..color = const Color(0xFFCE93D8));
  }

  @override
  bool shouldRepaint(covariant _LunaCatPainter oldDelegate) =>
      oldDelegate.mood != mood;
}

void _drawMoodEyesAndMouth(
  Canvas canvas,
  double w,
  double h,
  CharacterMood mood, {
  required bool isLuna,
}) {
  final dark = Paint()..color = const Color(0xFF2D2318);
  final shine = Paint()..color = Colors.white;

  // Eyes
  if (mood == CharacterMood.encourage) {
    // Left eye open, right eye gentle wink
    canvas.drawCircle(Offset(w * 0.39, h * 0.50), w * 0.045, dark);
    canvas.drawCircle(Offset(w * 0.378, h * 0.485), w * 0.017, shine);
    final wink = Paint()
      ..color = const Color(0xFF2D2318)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromCenter(
        center: Offset(w * 0.61, h * 0.51),
        width: w * 0.11,
        height: h * 0.08,
      ),
      math.pi,
      math.pi,
      false,
      wink,
    );
  } else {
    canvas.drawCircle(Offset(w * 0.39, h * 0.50), w * 0.045, dark);
    canvas.drawCircle(Offset(w * 0.61, h * 0.50), w * 0.045, dark);
    canvas.drawCircle(Offset(w * 0.378, h * 0.485), w * 0.017, shine);
    canvas.drawCircle(Offset(w * 0.598, h * 0.485), w * 0.017, shine);
  }

  // Nose
  final noseColor = isLuna ? const Color(0xFFEC407A) : const Color(0xFF5D4037);
  final nosePath = Path()
    ..moveTo(w * 0.46, h * 0.57)
    ..lineTo(w * 0.54, h * 0.57)
    ..lineTo(w * 0.50, h * 0.62)
    ..close();
  canvas.drawPath(nosePath, Paint()..color = noseColor);

  // Mouth by mood
  final mouthPaint = Paint()
    ..color = const Color(0xFF5D4037)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.2
    ..strokeCap = StrokeCap.round;

  if (mood == CharacterMood.correct) {
    // Gentle attentive 'o' mouth
    canvas.drawCircle(
      Offset(w * 0.50, h * 0.68),
      w * 0.04,
      mouthPaint,
    );
  } else {
    // Happy / Encourage smile
    final smile = Path()
      ..moveTo(w * 0.42, h * 0.65)
      ..quadraticBezierTo(w * 0.50, h * 0.72, w * 0.58, h * 0.65);
    canvas.drawPath(smile, mouthPaint);
  }
}

class _BrunoBearPainter extends CustomPainter {
  const _BrunoBearPainter({required this.mood});
  final CharacterMood mood;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, h),
      Paint()..color = const Color(0xFFEFEBE9),
    );
    final fur = Paint()..color = const Color(0xFF8D6E63);
    final innerEar = Paint()..color = const Color(0xFFD7CCC8);
    // Ears
    canvas.drawCircle(Offset(w * 0.25, h * 0.26), w * 0.13, fur);
    canvas.drawCircle(Offset(w * 0.75, h * 0.26), w * 0.13, fur);
    canvas.drawCircle(Offset(w * 0.25, h * 0.26), w * 0.07, innerEar);
    canvas.drawCircle(Offset(w * 0.75, h * 0.26), w * 0.07, innerEar);
    // Head
    canvas.drawCircle(Offset(w * 0.50, h * 0.54), w * 0.34, fur);
    // Snout
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.50, h * 0.63),
        width: w * 0.34,
        height: h * 0.22,
      ),
      Paint()..color = const Color(0xFFFFE0B2),
    );
    _drawMoodEyesAndMouth(canvas, w, h, mood, isLuna: false);
    // Bruno blue tie (蓝领带)
    final tie = Path()
      ..moveTo(w * 0.45, h * 0.78)
      ..lineTo(w * 0.55, h * 0.78)
      ..lineTo(w * 0.50, h * 0.96)
      ..close();
    canvas.drawPath(tie, Paint()..color = const Color(0xFF1E88E5));
  }

  @override
  bool shouldRepaint(covariant _BrunoBearPainter old) => old.mood != mood;
}

class _OllieOwlPainter extends CustomPainter {
  const _OllieOwlPainter({required this.mood});
  final CharacterMood mood;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, h),
      Paint()..color = const Color(0xFFE8EAF6),
    );
    final feathers = Paint()..color = const Color(0xFF5C6BC0);
    // Ear tufts
    final leftTuft = Path()
      ..moveTo(w * 0.22, h * 0.35)
      ..lineTo(w * 0.18, h * 0.14)
      ..lineTo(w * 0.36, h * 0.26)
      ..close();
    final rightTuft = Path()
      ..moveTo(w * 0.78, h * 0.35)
      ..lineTo(w * 0.82, h * 0.14)
      ..lineTo(w * 0.64, h * 0.26)
      ..close();
    canvas.drawPath(leftTuft, feathers);
    canvas.drawPath(rightTuft, feathers);
    // Head
    canvas.drawCircle(Offset(w * 0.50, h * 0.54), w * 0.35, feathers);
    // Owl eye rings
    final ringPaint = Paint()..color = Colors.white;
    canvas.drawCircle(Offset(w * 0.36, h * 0.48), w * 0.13, ringPaint);
    canvas.drawCircle(Offset(w * 0.64, h * 0.48), w * 0.13, ringPaint);
    _drawMoodEyesAndMouth(canvas, w, h, mood, isLuna: false);
    // Orange beak
    final beak = Path()
      ..moveTo(w * 0.45, h * 0.54)
      ..lineTo(w * 0.55, h * 0.54)
      ..lineTo(w * 0.50, h * 0.63)
      ..close();
    canvas.drawPath(beak, Paint()..color = const Color(0xFFFFB300));
    // Ollie round glasses (圆框眼镜)
    final glasses = Paint()
      ..color = const Color(0xFF37474F)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4;
    canvas.drawCircle(Offset(w * 0.37, h * 0.50), w * 0.11, glasses);
    canvas.drawCircle(Offset(w * 0.63, h * 0.50), w * 0.11, glasses);
    canvas.drawLine(Offset(w * 0.48, h * 0.50), Offset(w * 0.52, h * 0.50), glasses);
  }

  @override
  bool shouldRepaint(covariant _OllieOwlPainter old) => old.mood != mood;
}

class _RubyBunnyPainter extends CustomPainter {
  const _RubyBunnyPainter({required this.mood});
  final CharacterMood mood;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, h),
      Paint()..color = const Color(0xFFFCE4EC),
    );
    final fur = Paint()..color = Colors.white;
    final inner = Paint()..color = const Color(0xFFF48FB1);
    // Tall bunny ears
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w * 0.36, h * 0.22), width: w * 0.16, height: h * 0.34),
      fur,
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w * 0.64, h * 0.22), width: w * 0.16, height: h * 0.34),
      fur,
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w * 0.36, h * 0.22), width: w * 0.08, height: h * 0.22),
      inner,
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w * 0.64, h * 0.22), width: w * 0.08, height: h * 0.22),
      inner,
    );
    // Head
    canvas.drawCircle(Offset(w * 0.50, h * 0.58), w * 0.32, fur);
    // Pink cheeks
    final cheek = Paint()..color = const Color(0xFFF8BBD0);
    canvas.drawCircle(Offset(w * 0.30, h * 0.60), w * 0.06, cheek);
    canvas.drawCircle(Offset(w * 0.70, h * 0.60), w * 0.06, cheek);
    _drawMoodEyesAndMouth(canvas, w, h, mood, isLuna: true);
    // Ruby pink hairpin (粉发卡)
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(w * 0.64, h * 0.30), width: w * 0.16, height: h * 0.06),
        const Radius.circular(4),
      ),
      Paint()..color = const Color(0xFFFF4081),
    );
  }

  @override
  bool shouldRepaint(covariant _RubyBunnyPainter old) => old.mood != mood;
}

class _MiaPandaPainter extends CustomPainter {
  const _MiaPandaPainter({required this.mood});
  final CharacterMood mood;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, h),
      Paint()..color = const Color(0xFFE0F2F1),
    );
    final dark = Paint()..color = const Color(0xFF263238);
    // Round black ears
    canvas.drawCircle(Offset(w * 0.26, h * 0.27), w * 0.12, dark);
    canvas.drawCircle(Offset(w * 0.74, h * 0.27), w * 0.12, dark);
    // White face
    canvas.drawCircle(Offset(w * 0.50, h * 0.54), w * 0.34, Paint()..color = Colors.white);
    // Eye patches
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w * 0.36, h * 0.48), width: w * 0.16, height: h * 0.13),
      dark,
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w * 0.64, h * 0.48), width: w * 0.16, height: h * 0.13),
      dark,
    );
    // White eye dots + smile
    final eyeWhite = Paint()..color = Colors.white;
    canvas.drawCircle(Offset(w * 0.36, h * 0.47), w * 0.035, eyeWhite);
    canvas.drawCircle(Offset(w * 0.64, h * 0.47), w * 0.035, eyeWhite);
    canvas.drawCircle(Offset(w * 0.50, h * 0.58), w * 0.04, dark);
    final mouthPaint = Paint()
      ..color = const Color(0xFF26A69A)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round;
    final smile = Path()
      ..moveTo(w * 0.42, h * 0.65)
      ..quadraticBezierTo(w * 0.50, h * 0.72, w * 0.58, h * 0.65);
    canvas.drawPath(smile, mouthPaint);
    // Mia bamboo hairclip (竹子发夹)
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(w * 0.66, h * 0.28), width: w * 0.18, height: h * 0.06),
        const Radius.circular(4),
      ),
      Paint()..color = const Color(0xFF66BB6A),
    );
  }

  @override
  bool shouldRepaint(covariant _MiaPandaPainter old) => old.mood != mood;
}
