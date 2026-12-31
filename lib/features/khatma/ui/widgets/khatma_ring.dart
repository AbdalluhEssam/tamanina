// Hallmark · component: khatma ring · existing Tamanina visual system
import 'package:flutter/material.dart';

import '../../../home/ui/widgets/home_visuals.dart';

/// How much of the khatma is read, as a ring around a percentage.
class KhatmaRing extends StatelessWidget {
  const KhatmaRing({super.key, required this.progress, required this.size});

  final double progress;
  final double size;

  @override
  Widget build(BuildContext context) {
    final percent = MaterialLocalizations.of(
      context,
    ).formatDecimal((progress * 100).floor());
    return SizedBox.square(
      dimension: size,
      child: Stack(
        fit: StackFit.expand,
        children: [
          CircularProgressIndicator(
            value: progress,
            strokeWidth: size / 13,
            strokeCap: StrokeCap.round,
            color: HomePalette.gold,
            backgroundColor: HomePalette.mist.withValues(alpha: .2),
          ),
          Center(
            child: Text(
              '$percent%',
              textDirection: TextDirection.ltr,
              textScaler: TextScaler.noScaling,
              style: TextStyle(
                color: HomePalette.ivory,
                fontSize: size * .24,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
