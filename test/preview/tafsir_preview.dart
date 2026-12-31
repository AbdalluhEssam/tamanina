import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tamanina/features/chatbot/ui/widgets/markdown_text.dart';
import 'package:tamanina/features/home/ui/widgets/home_daily_inspiration.dart';
import 'package:tamanina/features/quran/data/services/mushaf_library.dart';
import 'package:tamanina/features/quran/data/services/mushaf_geometry.dart';
import 'package:tamanina/features/quran/ui/screens/simple_mushaf_page_screen.dart';
import 'package:tamanina/features/quran/ui/screens/tafsir_screen.dart';
import 'package:tamanina/features/quran/ui/widgets/tafsir_entry.dart';
import 'package:tamanina/features/quran/ui/widgets/tafsir_sheet.dart';

import 'preview.dart';

void main() {
  setUpAll(loadAppFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final (language, dark) in [('ar', true), ('ar', false), ('en', true)]) {
    final suffix = '${language}_${dark ? 'dark' : 'light'}';
    testWidgets('tafsir sheet $suffix', (tester) async {
      await tester.runAsync(() => AyahNotes.load(arabic: language == 'ar'));
      await capture(
        tester,
        'tafsir_sheet_$suffix',
        language: language,
        dark: dark,
        Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showTafsirSheet(context, number: 262),
              child: const Text('open'),
            ),
          ),
        ),
        before: () => tester.tap(find.text('open')),
      );
    });
    testWidgets('tafsir page $suffix', (tester) async {
      await tester.runAsync(() => AyahNotes.load(arabic: language == 'ar'));
      await capture(
        tester,
        'tafsir_page_$suffix',
        language: language,
        dark: dark,
        const TafsirScreen(initialPage: 604),
      );
    });
  }

  testWidgets('long press in the text mushaf', (tester) async {
    SharedPreferences.setMockInitialValues({'mushaf_print_layout': false});
    await tester.runAsync(() => AyahNotes.load(arabic: true));
    await tester.runAsync(MushafGeometry.instance.load);
    await capture(
      tester,
      'tafsir_from_text',
      const SimpleMushafPageScreen(initialPage: 604),
      before: () => tester.longPressAt(const Offset(195, 440)),
    );
  });

  for (final font in ['Amiri', 'NotoNaskhArabic', 'Scheherazade']) {
    testWidgets('text mushaf in $font', (tester) async {
      SharedPreferences.setMockInitialValues({
        'mushaf_print_layout': false,
        'mushaf_font_family': font,
      });
      await tester.runAsync(MushafGeometry.instance.load);
      await capture(
        tester,
        'text_mushaf_$font',
        const SimpleMushafPageScreen(initialPage: 293),
      );
    });
  }

  for (final page in [39, 159]) {
    testWidgets('small seen inside a word on page $page', (tester) async {
      SharedPreferences.setMockInitialValues({'mushaf_print_layout': false});
      await tester.runAsync(MushafGeometry.instance.load);
      await capture(
        tester,
        'seen_$page',
        dark: false,
        SimpleMushafPageScreen(initialPage: page),
      );
    });
  }

  testWidgets('verses from the assistant', (tester) async {
    await capture(
      tester,
      'assistant_verse',
      dark: false,
      Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              MarkdownText(
                MushafLibrary.keepPauses(MushafLibrary.verse(262).verse.text),
                style: const TextStyle(fontSize: 16, height: 1.6),
              ),
              const SizedBox(height: 24),
              const HomeDailyInspiration(),
            ],
          ),
        ),
      ),
    );
  });
}
