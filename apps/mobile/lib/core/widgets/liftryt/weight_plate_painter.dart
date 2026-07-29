import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Draws one Olympic weight plate, face-on. Deliberately painted with its
/// own neutral steel-gray tones (not the theme's UI-chrome `surface`/
/// `border` colors) — a loading indicator is illustrative, not a piece of
/// chrome, and a plate should read the same recognizable gray in both
/// light and dark mode. The rotation itself lives outside this painter
/// (a `RotationTransition` wraps it) so this class only ever paints once
/// per frame it actually needs to, not once per animation tick.
class WeightPlatePainter extends CustomPainter {
  const WeightPlatePainter({required this.isDark});

  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2;

    const steel = Color(0xFF8A8D93);
    final shadowTone = Color.lerp(steel, Colors.black, isDark ? 0.35 : 0.2)!;
    final highlightTone = Color.lerp(steel, Colors.white, 0.3)!;

    // Punch a true transparent hole through the plate rather than
    // painting it a guessed background color — this composites correctly
    // over any surface the indicator is placed on.
    canvas.saveLayer(Offset.zero & size, Paint());

    final bodyPaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.35, -0.4),
        radius: 1.05,
        colors: [highlightTone, steel, shadowTone],
        stops: const [0.0, 0.55, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawCircle(center, radius, bodyPaint);

    // A soft specular arc near the light source, like a real photographed
    // plate — subtle, never a cartoon shine streak.
    final highlightPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = radius * 0.14
      ..strokeCap = StrokeCap.round
      ..color = Colors.white.withValues(alpha: isDark ? 0.16 : 0.28);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius * 0.82),
      -math.pi * 0.85,
      math.pi * 0.35,
      false,
      highlightPaint,
    );

    // Two concentric detail grooves for depth.
    final groovePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1, radius * 0.03)
      ..color = shadowTone.withValues(alpha: 0.5);
    canvas
      ..drawCircle(center, radius * 0.72, groovePaint)
      ..drawCircle(center, radius * 0.58, groovePaint)
      // Outer rim definition.
      ..drawCircle(
        center,
        radius * 0.99,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1, radius * 0.04)
          ..color = shadowTone.withValues(alpha: 0.7),
      )
      // The center hole — cleared to fully transparent.
      ..drawCircle(center, radius * 0.24, Paint()..blendMode = BlendMode.clear)
      ..restore();
  }

  @override
  bool shouldRepaint(covariant WeightPlatePainter oldDelegate) =>
      oldDelegate.isDark != isDark;
}
