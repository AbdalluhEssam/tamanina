import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tamanina/features/quran/ui/screens/quran_tab_screen.dart';

import 'preview.dart';

void main() {
  setUpAll(loadAppFonts);
  testWidgets('quran tab', (tester) async {
    await capture(
      tester,
      'quran_tab',
      dark: false,
      const Scaffold(body: SafeArea(child: QuranTabScreen())),
    );
  });
}
