import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'character_provider.dart';

/// Vector CustomPainter avatar supporting Milo (lion) & Luna (cat) with 3 moods.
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
    final borderColor = character == CharacterId.luna
        ? const Color(0xFFAB47BC)
        : const Color(0xFFFF7043);

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        border: Border.all(color: borderColor, width: 3),
      ),
      child: ClipOval(
        child: CustomPaint(
          painter: character == CharacterId.luna
              ? _LunaCatPainter(mood: mood)
              : _MiloLionPainter(mood: mood),
        ),
      ),
    );
  }
}

/// Compact Milo / Luna pill toggle switch.
class CharacterToggleSwitch extends ConsumerWidget {
  const CharacterToggleSwitch({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final charState = ref.watch(characterProvider);
    final isMilo = charState.selected == CharacterId.milo;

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
            active: !isMilo,
            activeColor: const Color(0xFFAB47BC),
            onTap: () => ref
                .read(characterProvider.notifier)
                .selectCharacter(CharacterId.luna),
          ),
        ],
      ),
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
