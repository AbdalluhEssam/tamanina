import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart' show CupertinoTextFormFieldRow;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tamanina/core/theme/app_theme.dart';
import 'package:tamanina/features/hifz/data/hifz_lexicon.dart';
import 'package:tamanina/features/hifz/data/hifz_progress_store.dart';
import 'package:tamanina/features/hifz/ui/screens/hifz_screen.dart';
import 'package:tamanina/features/hifz/ui/widgets/hifz_word_chip.dart';

import 'support/hifz_fakes.dart';

void main() {
  final lexicon = HifzLexicon.parse(
    File('assets/data/hifz_words.txt').readAsStringSync(),
  );
  late FakeSpeech speech;
  late FakeAudio audio;
  final shots = Platform.environment['HIFZ_SHOTS'];

  setUpAll(() async {
    for (final (family, asset) in [
      ('Amiri', 'assets/fonts/amiri-400.ttf'),
      ('Amiri', 'assets/fonts/amiri-700.ttf'),
      ('Cairo', 'assets/fonts/cairo-400.ttf'),
    ]) {
      final loader = FontLoader(family)..addFont(rootBundle.load(asset));
      await loader.load();
    }
    final icons = File(
      '${Platform.environment['FLUTTER_ROOT'] ?? '/Users/abdalluh/development/flutter'}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    );
    if (icons.existsSync()) {
      final loader = FontLoader('MaterialIcons')
        ..addFont(Future.value(ByteData.sublistView(icons.readAsBytesSync())));
      await loader.load();
    }
    HifzLexicon.use(lexicon);
  });

  Future<void> open(
    WidgetTester tester, {
    int page = 1,
    bool dark = false,
    Locale locale = const Locale('ar'),
    TargetPlatform platform = TargetPlatform.android,
    Size size = const Size(390, 844),
  }) async {
    SharedPreferences.setMockInitialValues({'hifz_mic_explained': true});
    tester.view
      ..physicalSize = size * 3
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    speech = FakeSpeech();
    audio = FakeAudio();
    final store = await HifzStore.open();
    await tester.pumpWidget(
      RepaintBoundary(
        key: const ValueKey('shot'),
        child: MaterialApp(
          locale: locale,
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          theme:
              (dark
                      ? AppTheme.darkThemeWithFont(null)
                      : AppTheme.lightThemeWithFont(null))
                  .copyWith(platform: platform),
          home: HifzScreen(
            initialPage: page,
            speech: speech,
            audio: audio,
            store: store,
          ),
        ),
      ),
    );
    // Shared preferences and settings load on real time.
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 40)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> shot(WidgetTester tester, String name) async {
    if (shots == null) return;
    await tester.runAsync(() async {
      final boundary =
          tester.renderObject(find.byKey(const ValueKey('shot')))
              as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 1);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await File('$shots/$name.png').writeAsBytes(bytes!.buffer.asUint8List());
    });
  }

  Color? inkOf(WidgetTester tester, int index) {
    final chip = find.byType(HifzWordChip).at(index);
    final style = tester.widget<AnimatedDefaultTextStyle>(
      find.descendant(
        of: chip,
        matching: find.byType(AnimatedDefaultTextStyle),
      ),
    );
    return style.style.color;
  }

  testWidgets('shows the page with every word veiled', (tester) async {
    await open(tester);
    expect(find.byType(HifzWordChip), findsNWidgets(29));
    for (var i = 0; i < 29; i++) {
      expect(inkOf(tester, i), Colors.transparent, reason: 'word $i');
    }
    await shot(tester, '1_idle');
  });

  Future<void> settle(WidgetTester tester, [int ms = 1300]) async {
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(Duration(milliseconds: ms));
  }

  List<String> say(int from, int to) => [
    for (final w in lexicon.page(1).words.sublist(from, to)) ...w.tokens,
  ];

  testWidgets('words appear as they are recited and mistakes turn red', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(find.byIcon(Icons.mic_rounded));
    await tester.pump(const Duration(milliseconds: 100));
    expect(speech.starts, 1);

    final heard = say(0, 12)..[8] = 'الشكر';
    speech.say(heard.join(' '));
    await settle(tester);
    // Words 0..10 are settled; the last word heard may still change.
    expect(inkOf(tester, 0), isNot(Colors.transparent));
    expect(inkOf(tester, 5), isNot(Colors.transparent));
    expect(inkOf(tester, 8), const Color(0xFFB3261E), reason: 'wrong word');
    expect(inkOf(tester, 20), Colors.transparent);
    // The correction appears under the page at once.
    expect(find.textContaining('الشكر'), findsOneWidget);
    await shot(tester, '3_listening');

    // Tapping the red word offers the right reading.
    await tester.tap(find.byType(HifzWordChip).at(8));
    await tester.pumpAndSettle();
    expect(find.text('استمع للنطق الصحيح'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(BottomSheet),
        matching: find.textContaining('الشكر'),
      ),
      findsOneWidget,
    );
    await shot(tester, '4_word_sheet');
    await tester.tap(find.text('استمع للنطق الصحيح'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(audio.played, ['1:3:1']);
    await tester.tap(find.text('أعد المحاولة'));
    await tester.pumpAndSettle();
    expect(inkOf(tester, 8), Colors.transparent);
  });

  testWidgets('finishing the page shows the result', (tester) async {
    await open(tester);
    await tester.tap(find.byIcon(Icons.mic_rounded));
    await tester.pump(const Duration(milliseconds: 100));
    final heard = say(0, 29)..[5] = 'الشكر';
    speech.say(heard.join(' '), isFinal: true);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
    expect(find.text('٩٧٪'), findsOneWidget);
    expect(find.text('كلمات للمراجعة'), findsOneWidget);
    await shot(tester, '5_summary');
  });

  testWidgets('dark mode and English', (tester) async {
    await open(tester, dark: true, locale: const Locale('en'));
    await tester.tap(find.byIcon(Icons.mic_rounded));
    await tester.pump(const Duration(milliseconds: 100));
    speech.say(say(0, 14).join(' '));
    await settle(tester);
    expect(find.text('Hint'), findsOneWidget);
    await shot(tester, '6_dark_en');
  });

  testWidgets('a long page scrolls to keep up and stays right to left', (
    tester,
  ) async {
    await open(tester, page: 50);
    expect(tester.takeException(), isNull);
    await shot(tester, '7_page50');
  });

  testWidgets('iOS page picker accepts Arabic digits at a large text size', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await open(
      tester,
      platform: TargetPlatform.iOS,
      size: const Size(320, 640),
    );
    await tester.tap(find.text('صفحة ١، الجزء ١'));
    await tester.pumpAndSettle();
    expect(find.byType(CupertinoTextFormFieldRow), findsOneWidget);
    await tester.enterText(find.byType(EditableText), '٢');
    await tester.tap(find.text('انتقل'));
    await tester.pump(const Duration(milliseconds: 350));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pumpAndSettle();
    expect(find.text('صفحة ٢، الجزء ١'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
