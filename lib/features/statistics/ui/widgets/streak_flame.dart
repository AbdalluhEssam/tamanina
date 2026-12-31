// Hallmark · component: streak flame · existing Tamanina visual system
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../home/ui/widgets/home_visuals.dart';

/// A flame in the arch of a mihrab: the light the user keeps burning.
///
/// It is dim while today's worship is still open.
class StreakFlame extends StatelessWidget {
  const StreakFlame({
    super.key,
    this.size = 96,
    this.lit = true,
    this.framed = true,
  });

  final double size;
  final bool lit;

  /// Draws the arch around the flame. Small flames stand alone.
  final bool framed;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: lit ? 1 : 0),
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 700),
      curve: Curves.easeOutBack,
      builder: (context, light, _) => CustomPaint(
        size: framed ? Size(size, size * 1.18) : Size(size * .78, size),
        painter: _FlamePainter(
          light: light,
          framed: framed,
          // The arch only stands on the app's dark green artwork.
          unlit: framed ? HomePalette.mist : HomePalette.of(context).muted,
        ),
      ),
    ),
  );
}

class _FlamePainter extends CustomPainter {
  const _FlamePainter({
    required this.light,
    required this.framed,
    required this.unlit,
  });

  final double light;
  final bool framed;
  final Color unlit;

  static const _ember = Color(0xFFE08A3C);
  static const _core = Color(0xFFFFF1CC);

  @override
  void paint(Canvas canvas, Size size) {
    final glow = light.clamp(0.0, 1.0);
    var flame = Offset.zero & size;
    if (framed) {
      _paintArch(canvas, size, glow);
      final width = size.width * .46;
      flame = Rect.fromCenter(
        center: Offset(size.width / 2, size.height * .6),
        width: width,
        height: width * 1.36,
      );
    }
    // The flame grows from its foot as it lights.
    final foot = flame.bottomCenter;
    canvas
      ..save()
      ..translate(foot.dx, foot.dy)
      ..scale(.86 + .14 * light)
      ..translate(-foot.dx, -foot.dy);
    final outer = _flame(flame);
    canvas.drawPath(
      outer,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(unlit, HomePalette.goldLight, glow)!,
            Color.lerp(unlit.withValues(alpha: .5), HomePalette.gold, glow)!,
            Color.lerp(unlit.withValues(alpha: .3), _ember, glow)!,
          ],
          stops: const [0, .5, 1],
        ).createShader(flame),
    );
    final inner = Rect.fromLTWH(
      flame.left + flame.width * .27,
      flame.top + flame.height * .5,
      flame.width * .46,
      flame.height * .46,
    );
    canvas
      ..drawPath(
        _flame(inner),
        Paint()..color = _core.withValues(alpha: .12 + .8 * glow),
      )
      ..restore();
  }

  void _paintArch(Canvas canvas, Size size, double glow) {
    final frame = (Offset.zero & size).deflate(size.width * .03);
    if (glow > 0) {
      final center = Offset(size.width / 2, size.height * .62);
      canvas.drawCircle(
        center,
        size.width * .5,
        Paint()
          ..shader =
              RadialGradient(
                colors: [
                  HomePalette.gold.withValues(alpha: .34 * glow),
                  HomePalette.gold.withValues(alpha: 0),
                ],
              ).createShader(
                Rect.fromCircle(center: center, radius: size.width * .5),
              ),
      );
    }
    final color = Color.lerp(unlit, HomePalette.gold, glow)!;
    void line(Rect rect, double width, double alpha) => canvas.drawPath(
      _arch(rect),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeJoin = StrokeJoin.round
        ..color = color.withValues(alpha: alpha),
    );
    line(frame, math.max(1.2, size.width * .018), .9);
    line(frame.deflate(size.width * .055), 1, .4);
  }

  /// A pointed arch standing on a flat sill.
  Path _arch(Rect rect) {
    final spring = rect.top + rect.height * .44;
    return Path()
      ..moveTo(rect.left, rect.bottom)
      ..lineTo(rect.left, spring)
      ..cubicTo(
        rect.left,
        rect.top + rect.height * .2,
        rect.left + rect.width * .34,
        rect.top + rect.height * .12,
        rect.center.dx,
        rect.top,
      )
      ..cubicTo(
        rect.right - rect.width * .34,
        rect.top + rect.height * .12,
        rect.right,
        rect.top + rect.height * .2,
        rect.right,
        spring,
      )
      ..lineTo(rect.right, rect.bottom)
      ..close();
  }

  Path _flame(Rect rect) {
    double x(double value) => rect.left + rect.width * value;
    double y(double value) => rect.top + rect.height * value;
    return Path()
      ..moveTo(x(.56), y(0))
      ..cubicTo(x(.6), y(.22), x(1), y(.36), x(1), y(.66))
      ..cubicTo(x(1), y(.86), x(.78), y(1), x(.5), y(1))
      ..cubicTo(x(.22), y(1), x(0), y(.86), x(0), y(.64))
      ..cubicTo(x(0), y(.48), x(.1), y(.38), x(.2), y(.28))
      ..cubicTo(x(.22), y(.38), x(.27), y(.43), x(.34), y(.45))
      ..cubicTo(x(.32), y(.28), x(.4), y(.1), x(.56), y(0))
      ..close();
  }

  @override
  bool shouldRepaint(_FlamePainter old) =>
      old.light != light || old.framed != framed || old.unlit != unlit;
}
