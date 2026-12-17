// Hallmark v2 · custom Flutter app · an open book under a mihrab
// The current reading position and prayer time carry the home screen.
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/services.dart' show SystemUiOverlayStyle;

import 'app_colors.dart';

class AppTheme {
  static const _lightPrimary = Color(0xFF19283D);
  static const night = AppColors.backgroundDark;
  static const gold = AppColors.darkAccent;
  static const paper = Color(0xFFF6F4EF);
  static const ink = Color(0xFF20293A);
  static const lightBorder = Color(0xFFE2DAC8);

  // سمة المصحف الورقي الدافئ (ورق المصحف العثماني الكلاسيكي)
  static const creamPaper = Color(0xFFFAF6ED);
  static const creamSurface = Color(0xFFF3EDE0);
  static const creamInk = Color(0xFF22262E);
  static const creamGold = Color(0xFF8C642B);
  static const creamBorder = Color(0xFFDECFA8);

  /// A clear status bar, and a navigation bar that continues the [bottom] edge
  /// of the page. Flutter's own styles draw a grey veil and a black strip there.
  static SystemUiOverlayStyle systemBars(Brightness page, Color bottom) {
    final icons = page == Brightness.dark ? Brightness.light : Brightness.dark;
    return SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarBrightness: page,
      statusBarIconBrightness: icons,
      systemStatusBarContrastEnforced: false,
      systemNavigationBarColor: bottom,
      systemNavigationBarDividerColor: bottom,
      systemNavigationBarIconBrightness: icons,
      systemNavigationBarContrastEnforced: false,
    );
  }

  static Color _overlayPaper(ColorScheme scheme) =>
      scheme.brightness == Brightness.dark
      ? scheme.surfaceContainerLow
      : Color.lerp(scheme.surface, creamPaper, .55)!;

  static BottomSheetThemeData _sheets(ColorScheme scheme) =>
      BottomSheetThemeData(
        backgroundColor: _overlayPaper(scheme),
        modalBackgroundColor: _overlayPaper(scheme),
        surfaceTintColor: Colors.transparent,
        modalElevation: 0,
        dragHandleColor: scheme.outline,
        dragHandleSize: const Size(32, 4),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      );

  static DialogThemeData _dialogs(ColorScheme scheme) => DialogThemeData(
    backgroundColor: _overlayPaper(scheme),
    surfaceTintColor: Colors.transparent,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
  );

  static ThemeData lightThemeWithFont(String? font) =>
      _build(Brightness.light, font);
  static ThemeData darkThemeWithFont(String? font) =>
      _build(Brightness.dark, font);

  static ThemeData readingTheme(ThemeData appTheme, String preference) {
    if (appTheme.brightness == Brightness.dark) return appTheme;
    final font = appTheme.textTheme.bodyMedium?.fontFamily ?? 'System';
    return switch (preference) {
      'cream' => creamThemeWithFont(font).copyWith(platform: appTheme.platform),
      'dark' => darkThemeWithFont(font).copyWith(platform: appTheme.platform),
      _ => appTheme,
    };
  }

  static final _darkScheme =
      ColorScheme.fromSeed(
        seedColor: AppColors.surfaceDarkRaised,
        brightness: Brightness.dark,
      ).copyWith(
        primary: gold,
        onPrimary: AppColors.onDarkAccent,
        primaryContainer: AppColors.surfaceDarkRaised,
        onPrimaryContainer: AppColors.textOnSurfaceDark,
        secondary: gold,
        onSecondary: AppColors.onDarkAccent,
        // One step above the raised green; brown or olive looks muddy here.
        secondaryContainer: const Color(0xFF1E4B3E),
        onSecondaryContainer: AppColors.textOnSurfaceDark,
        tertiary: AppColors.darkMuted,
        onTertiary: night,
        tertiaryContainer: AppColors.surfaceDarkRaised,
        onTertiaryContainer: AppColors.textOnSurfaceDark,
        surface: AppColors.surfaceDark,
        surfaceDim: night,
        surfaceBright: AppColors.surfaceDarkRaised,
        surfaceContainerLowest: night,
        surfaceContainerLow: AppColors.surfaceDark,
        surfaceContainer: AppColors.surfaceDark,
        surfaceContainerHigh: AppColors.surfaceDarkRaised,
        surfaceContainerHighest: AppColors.surfaceDarkRaised,
        onSurface: AppColors.textOnSurfaceDark,
        onSurfaceVariant: AppColors.darkMuted,
        outline: const Color(0xFF729084),
        outlineVariant: AppColors.dividerDark,
        inverseSurface: AppColors.textOnSurfaceDark,
        onInverseSurface: night,
        inversePrimary: AppColors.surfaceDarkRaised,
        surfaceTint: gold,
      );

  static ThemeData creamThemeWithFont(String? font) {
    const scheme = ColorScheme(
      brightness: Brightness.light,
      primary: creamGold,
      onPrimary: Colors.white,
      primaryContainer: Color(0xFFEADBBE),
      onPrimaryContainer: creamInk,
      secondary: creamGold,
      onSecondary: Colors.white,
      secondaryContainer: Color(0xFFF2E7CD),
      onSecondaryContainer: Color(0xFF52390F),
      surface: creamSurface,
      onSurface: creamInk,
      onSurfaceVariant: Color(0xFF6B583E),
      outlineVariant: creamBorder,
      surfaceContainerLowest: creamPaper,
      surfaceContainerLow: Color(0xFFF7F1E5),
      surfaceContainer: creamSurface,
      surfaceContainerHigh: Color(0xFFEDE5D4),
      surfaceContainerHighest: Color(0xFFE8DFCC),
      inverseSurface: creamInk,
      onInverseSurface: creamPaper,
      error: Color(0xFFBA1A1A),
      onError: Colors.white,
      errorContainer: Color(0xFFFFDAD6),
      onErrorContainer: Color(0xFF410002),
      outline: Color(0xFFA08C66),
    );
    return _components(scheme, creamPaper, font);
  }

  static ThemeData _build(Brightness brightness, String? font) {
    final dark = brightness == Brightness.dark;
    final scheme = dark
        ? _darkScheme
        : ColorScheme.fromSeed(seedColor: _lightPrimary).copyWith(
            primary: _lightPrimary,
            onPrimary: Colors.white,
            primaryContainer: const Color(0xFFE4EAF3),
            onPrimaryContainer: _lightPrimary,
            secondary: const Color(0xFF765523),
            secondaryContainer: const Color(0xFFF4E6CC),
            onSecondaryContainer: const Color(0xFF52390F),
            surface: Colors.white,
            onSurface: ink,
            onSurfaceVariant: const Color(0xFF586274),
            outline: const Color(0xFF8C8676),
            outlineVariant: lightBorder,
            onSecondary: Colors.white,
            tertiary: const Color(0xFF765523),
            onTertiary: Colors.white,
            tertiaryContainer: const Color(0xFFF4E6CC),
            onTertiaryContainer: const Color(0xFF52390F),
            // The seed is navy, so every tone it derives is a cold grey. Menus,
            // sheets, switches and chips use these, and must match the paper.
            surfaceDim: const Color(0xFFE6E1D6),
            surfaceBright: Colors.white,
            surfaceContainerLowest: Colors.white,
            surfaceContainerLow: const Color(0xFFFBF9F4),
            surfaceContainer: const Color(0xFFF6F3EC),
            surfaceContainerHigh: const Color(0xFFF1EDE3),
            surfaceContainerHighest: const Color(0xFFEBE6DA),
            inverseSurface: _lightPrimary,
            onInverseSurface: paper,
          );
    return _components(scheme, dark ? night : paper, font);
  }

  /// The component themes shared by the light, dark and warm-paper schemes.
  static ThemeData _components(
    ColorScheme scheme,
    Color background,
    String? font,
  ) {
    final overlay = _overlayPaper(scheme);
    final theme = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      bottomSheetTheme: _sheets(scheme),
      dialogTheme: _dialogs(scheme),
      scaffoldBackgroundColor: background,
      fontFamily: font == 'System' ? null : font ?? 'Cairo',
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: PredictiveBackPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        },
      ),
    );
    return theme.copyWith(
      textTheme: theme.textTheme.copyWith(
        headlineMedium: theme.textTheme.headlineMedium?.copyWith(
          fontWeight: FontWeight.w700,
        ),
        titleLarge: theme.textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w700,
        ),
        titleMedium: theme.textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.w700,
        ),
        bodyLarge: theme.textTheme.bodyLarge?.copyWith(height: 1.55),
        bodyMedium: theme.textTheme.bodyMedium?.copyWith(height: 1.5),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        foregroundColor: scheme.onSurface,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        scrolledUnderElevation: 0,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surface,
        indicatorColor: scheme.secondaryContainer,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: scheme.surface,
        indicatorColor: scheme.secondaryContainer,
        useIndicator: true,
      ),
      cardTheme: CardThemeData(
        color: scheme.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      dividerTheme: DividerThemeData(color: scheme.outlineVariant),
      popupMenuTheme: PopupMenuThemeData(
        color: overlay,
        surfaceTintColor: Colors.transparent,
        elevation: 3,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: scheme.surface,
        selectedColor: scheme.secondaryContainer,
        surfaceTintColor: Colors.transparent,
        side: BorderSide(color: scheme.outlineVariant),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(minimumSize: const Size(48, 48)),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: scheme.inverseSurface,
        contentTextStyle: TextStyle(color: scheme.onInverseSurface),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }
}
