import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tamanina/features/tasbeeh/data/tasbeeh_virtue.dart';
import 'package:tamanina/features/tasbeeh/ui/widgets/tasbeeh_complete_sheet.dart';

import 'preview.dart';

void main() {
  setUpAll(loadAppFonts);
  for (final (language, dark) in [('ar', true), ('ar', false), ('en', true)]) {
    testWidgets('tasbeeh $language $dark', (tester) async {
      await capture(
        tester,
        'tasbeeh_${language}_${dark ? 'dark' : 'light'}',
        language: language,
        dark: dark,
        Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => showTasbeehComplete(
                  context,
                  phrase: 'سُبْحَانَ اللَّهِ وَبِحَمْدِهِ',
                  rounds: 3,
                  hadithId: TasbeehVirtue.forMode(3, arabic: language == 'ar'),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
        before: () => tester.tap(find.text('open')),
      );
    });
  }
}
