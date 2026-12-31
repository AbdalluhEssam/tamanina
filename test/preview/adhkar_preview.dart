import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tamanina/core/content/hadith_library.dart';
import 'package:tamanina/core/services/service_locator.dart';
import 'package:tamanina/features/adhkar/adhkar.dart';
import 'package:tamanina/features/quran/ui/widgets/tafsir_entry.dart';

import 'preview.dart';

void main() {
  setUpAll(loadAppFonts);
  setUp(() async {
    rootBundle.clear();
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    sl
      ..registerSingleton(prefs)
      ..registerFactory(() => AdhkarCubit(prefs));
  });
  tearDown(sl.reset);

  for (final (language, dark) in [('ar', false), ('ar', true), ('en', false)]) {
    final suffix = '${language}_${dark ? 'dark' : 'light'}';
    testWidgets('hub $suffix', (tester) async {
      await capture(
        tester,
        'adhkar_hub_$suffix',
        language: language,
        dark: dark,
        const AdhkarScreen(),
      );
    });
    for (final category in AdhkarCategory.values) {
      testWidgets('${category.name} $suffix', (tester) async {
        await tester.runAsync(HadithLibrary.load);
        await tester.runAsync(() => AyahNotes.load(arabic: language == 'ar'));
        await capture(
          tester,
          'adhkar_${category.name}_$suffix',
          language: language,
          dark: dark,
          size: const Size(390, 1500),
          AdhkarDetailScreen(category: category),
          before: () => tester.tap(
            find
                .text(
                  language == 'ar' ? 'المعنى والمصدر' : 'Meaning and source',
                )
                .first,
          ),
        );
      });
    }
  }
}
