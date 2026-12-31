import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tamanina/core/theme/app_theme.dart';
import 'package:tamanina/features/quran/data/services/recitation_playback.dart';
import 'package:tamanina/features/quran/ui/screens/mushaf_settings_screen.dart';
import 'package:tamanina/features/quran/ui/widgets/recitation_bar.dart';

class _FakeRecitation extends BaseAudioHandler implements RecitationPlayback {
  final calls = <String>[];

  @override
  Future<void> play() async => calls.add('play');

  @override
  Future<void> pause() async => calls.add('pause');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  Widget app(Widget home, {double textScale = 1}) => MaterialApp(
    locale: const Locale('ar'),
    supportedLocales: const [Locale('ar'), Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: AppTheme.lightThemeWithFont(null),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(textScaler: TextScaler.linear(textScale)),
      child: child!,
    ),
    home: home,
  );

  testWidgets('the recitation bar steps the speed and fits a narrow phone', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(320, 640)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final player = _FakeRecitation();
    var speed = 1.0;
    var choosing = 0;
    await tester.pumpWidget(
      app(
        textScale: 1.6,
        StatefulBuilder(
          builder: (context, setState) => Scaffold(
            bottomNavigationBar: RecitationBar(
              player: player,
              surahName: 'البقرة',
              ayah: 255,
              verseText:
                  'ٱللَّهُ لَآ إِلَـٰهَ إِلَّا هُوَ ٱلْحَىُّ ٱلْقَيُّومُ',
              repeat: 1,
              continuous: true,
              speed: speed,
              reciter: 'محمد صديق المنشاوي',
              onReciter: () => choosing++,
              onRepeat: () {},
              onContinuous: () {},
              onSpeed: (value) => setState(() => speed = value),
              onStop: () {},
            ),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('محمد صديق المنشاوي'));
    expect(choosing, 1);
    final seen = <double>[];
    for (var i = 0; i < recitationSpeeds.length; i++) {
      await tester.tap(find.byTooltip('سرعة التلاوة'));
      await tester.pump();
      seen.add(speed);
    }
    expect(seen, [1.25, 1.5, .75, 1]);

    player.playbackState.add(PlaybackState(playing: true));
    await tester.pump();
    await tester.tap(find.byTooltip('إيقاف مؤقت'));
    player.playbackState.add(PlaybackState());
    await tester.pump();
    await tester.pump();
    await tester.tap(find.byTooltip('تشغيل'));
    expect(player.calls, ['pause', 'play']);
  });

  testWidgets('the reciter can be chosen with the printed page layout', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'mushaf_print_layout': true});
    await tester.pumpWidget(app(const MushafSettingsScreen()));
    await tester.pumpAndSettle();
    expect(find.text('القارئ'), findsOneWidget);
    expect(find.text('حجم الخط'), findsNothing);
  });

  test('menus and controls are drawn on paper tones, not cold greys', () {
    for (final theme in [
      AppTheme.lightThemeWithFont(null),
      AppTheme.creamThemeWithFont(null),
    ]) {
      final scheme = theme.colorScheme;
      for (final color in [
        scheme.surfaceContainerLow,
        scheme.surfaceContainer,
        scheme.surfaceContainerHigh,
        scheme.surfaceContainerHighest,
        scheme.outline,
        scheme.outlineVariant,
      ]) {
        expect(color.r, greaterThanOrEqualTo(color.b), reason: '$color');
      }
    }
  });
}
