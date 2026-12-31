import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tamanina/core/content/hadith_library.dart';
import 'package:tamanina/features/home/ui/widgets/home_quick_actions.dart';
import 'package:tamanina/features/zakat/ui/screens/zakat_screen.dart';

import 'preview.dart';

void main() {
  setUpAll(() async {
    await loadAppFonts();
    await HadithLibrary.load();
  });

  for (final (language, dark) in [('ar', true), ('ar', false), ('en', false)]) {
    final suffix = '${language}_${dark ? 'dark' : 'light'}';
    testWidgets('zakat $suffix', (tester) async {
      await capture(
        tester,
        'zakat_$suffix',
        language: language,
        dark: dark,
        size: const Size(390, 1600),
        const ZakatScreen(),
        before: () async {
          for (final (index, text) in [
            '5000',
            '700000',
            '120000',
          ].indexed) {
            await tester.enterText(find.byType(TextField).at(index), text);
          }
        },
      );
    });
    testWidgets('quick actions $suffix', (tester) async {
      await capture(
        tester,
        'quick_$suffix',
        language: language,
        dark: dark,
        size: const Size(360, 420),
        const Scaffold(
          body: SafeArea(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: HomeQuickActions(),
            ),
          ),
        ),
      );
    });
  }
}
