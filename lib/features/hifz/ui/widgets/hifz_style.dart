import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';

/// Colors of the recitation test, taken from the reader so the two feel alike.
class HifzPalette {
  const HifzPalette._({
    required this.paper,
    required this.ink,
    required this.gold,
    required this.veil,
    required this.error,
    required this.dark,
  });

  final Color paper;
  final Color ink;
  final Color gold;

  /// Fill of a word that has not been said yet.
  final Color veil;
  final Color error;
  final bool dark;

  factory HifzPalette.of(BuildContext context, {bool warmPaper = false}) {
    final scheme = Theme.of(context).colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    return HifzPalette._(
      dark: dark,
      paper: dark
          ? scheme.surface
          : warmPaper
          ? const Color(0xFFFFF5DE)
          : const Color(0xFFFFFEF8),
      ink: scheme.onSurface,
      gold: dark ? AppTheme.gold : const Color(0xFF8C642B),
      veil: dark
          ? AppTheme.gold.withValues(alpha: .12)
          : warmPaper
          ? const Color(0xFFF1E3C3)
          : const Color(0xFFF1EADB),
      error: dark ? const Color(0xFFFF8A80) : const Color(0xFFB3261E),
    );
  }
}

String arabicDigits(int number) => number
    .toString()
    .split('')
    .map((digit) => '٠١٢٣٤٥٦٧٨٩'[int.parse(digit)])
    .join();

/// [number] in the digits of the app language.
String localDigits(BuildContext context, int number) =>
    Localizations.localeOf(context).languageCode == 'ar'
    ? arabicDigits(number)
    : '$number';

String percent(BuildContext context, double value) =>
    '${localDigits(context, (value * 100).round())}${Localizations.localeOf(context).languageCode == 'ar' ? '٪' : '%'}';
