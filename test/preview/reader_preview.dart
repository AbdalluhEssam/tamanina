import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tamanina/features/hifz/data/hifz_lexicon.dart';
import 'package:tamanina/features/hifz/data/hifz_progress_store.dart';
import 'package:tamanina/features/hifz/ui/screens/hifz_screen.dart';
import 'package:tamanina/features/quran/ui/widgets/reciter_sheet.dart';

import '../support/hifz_fakes.dart';
import 'preview.dart';

void main() {
  setUpAll(loadAppFonts);

  testWidgets('reciter sheet', (tester) async {
    SharedPreferences.setMockInitialValues({'recitation_reciter': 'ar.minshawi'});
    await capture(
      tester,
      'reciters',
      Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => showReciterSheet(context),
            child: const Text('open'),
          ),
        ),
      ),
      before: () => tester.tap(find.text('open')),
    );
  });

  for (final dark in [true, false]) {
    testWidgets('hifz correction $dark', (tester) async {
      SharedPreferences.setMockInitialValues({'hifz_mic_explained': true});
      final speech = FakeSpeech();
      final lexicon = (await tester.runAsync(HifzLexicon.load))!;
      final words = [for (final w in lexicon.page(1).words) ...w.tokens];
      await capture(
        tester,
        'hifz_${dark ? 'dark' : 'light'}',
        dark: dark,
        HifzScreen(
          initialPage: 1,
          speech: speech,
          audio: FakeAudio(),
          store: HifzStore(await SharedPreferences.getInstance()),
        ),
        before: () async {
          await tester.tap(find.text('ابدأ التسميع'));
          await tester.pump(const Duration(milliseconds: 100));
          speech.say(
            [...words.take(5), 'الشكر', ...words.skip(6).take(6)].join(' '),
            isFinal: true,
          );
        },
      );
    });
  }

  testWidgets('hifz words with pause signs', (tester) async {
    SharedPreferences.setMockInitialValues({'hifz_mic_explained': true});
    final speech = FakeSpeech();
    final lexicon = (await tester.runAsync(HifzLexicon.load))!;
    final words = [for (final w in lexicon.page(3).words) ...w.tokens];
    await capture(
      tester,
      'hifz_pauses',
      HifzScreen(
        initialPage: 3,
        speech: speech,
        audio: FakeAudio(),
        store: HifzStore(await SharedPreferences.getInstance()),
      ),
      before: () async {
        await tester.tap(find.text('ابدأ التسميع'));
        await tester.pump(const Duration(milliseconds: 100));
        speech.say(words.take(60).join(' '), isFinal: true);
      },
    );
  });
}
