// Hallmark · component: moon of the day · existing Tamanina visual system
import 'dart:math' as math;

import 'package:flutter/material.dart';

/// The moon as it looks on a [day] of a lunar month: a thin crescent on the
/// first, full in the middle, and thin again at the end.
class Moon extends StatelessWidget {
  const Moon({
    super.key,
    required this.day,
    required this.size,
    required this.light,
    required this.shade,
  });

  final int day;
  final double size;
  final Color light;

  /// The part of the disc that is not lit.
  final Color shade;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: Size.square(size),
      painter: _MoonPainter(day: day, light: light, shade: shade),
    ),
  );
}

class _MoonPainter extends CustomPainter {
  const _MoonPainter({
    required this.day,
    required this.light,
    required this.shade,
  });

  static const _cycle = 29.53;

  final int day;
  final Color light;
  final Color shade;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = size.shortestSide / 2;
    canvas
      ..translate(size.width / 2, size.height / 2)
      ..drawCircle(Offset.zero, radius, Paint()..color = shade);

    final phase = (day / _cycle).clamp(0.0, 1.0);
    // The lit side turns over at the full moon.
    if (phase > .5) canvas.scale(-1, 1);
    final edge = math.cos(2 * math.pi * phase);
    final disc = Rect.fromCircle(center: Offset.zero, radius: radius);
    final shadowEdge = Rect.fromCenter(
      center: Offset.zero,
      width: 2 * radius * edge.abs(),
      height: 2 * radius,
    );
    canvas.drawPath(
      Path()
        ..arcTo(disc, -math.pi / 2, math.pi, true)
        ..arcTo(shadowEdge, math.pi / 2, edge > 0 ? -math.pi : math.pi, false)
        ..close(),
      Paint()
        ..color = light
        ..isAntiAlias = true,
    );
  }

  @override
  bool shouldRepaint(_MoonPainter old) =>
      old.day != day || old.light != light || old.shade != shade;
}
