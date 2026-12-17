import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:tamanina/features/hifz/data/hifz_speech.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  final messenger = binding.defaultBinaryMessenger;
  const channel = MethodChannel('plugin.csdcorp.com/speech_to_text');

  Future<void> notify(String method, String argument) async {
    await messenger.handlePlatformMessage(
      channel.name,
      const StandardMethodCodec().encodeMethodCall(
        MethodCall(method, argument),
      ),
      (_) {},
    );
  }

  Future<void> error(String code) =>
      notify('notifyError', jsonEncode({'errorMsg': code, 'permanent': true}));

  testWidgets('Android can listen in Arabic when the locale query stalls', (
    tester,
  ) async {
    final locales = Completer<List<String>>();
    String? selectedLocale;
    messenger.setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'locales':
          return locales.future;
        case 'listen':
          selectedLocale = call.arguments['localeId'] as String;
          return true;
        default:
          return true;
      }
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    final speech = SystemHifzSpeech(SpeechToText.withMethodChannel());
    final preparing = speech.prepare();
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    expect(await preparing, HifzSpeechSetup.ready);
    final ends = <HifzSpeechEnd>[];
    await speech.start(onResult: (_, _) {}, onLevel: (_) {}, onEnd: ends.add);
    expect(selectedLocale, 'ar-SA');
    await notify('notifyStatus', 'listening');
    await error('error_speech_timeout');
    expect(ends, [HifzSpeechEnd.done]);
    locales.complete([]);
    await speech.dispose();
  });

  testWidgets('reopening Hifz rebinds callbacks and reports the actual error', (
    tester,
  ) async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'locales') return ['ar_SA:Arabic'];
      return true;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final engine = SpeechToText.withMethodChannel();
    final first = SystemHifzSpeech(engine);
    final firstEnds = <HifzSpeechEnd>[];
    expect(await first.prepare(), HifzSpeechSetup.ready);
    await first.start(
      onResult: (_, _) {},
      onLevel: (_) {},
      onEnd: firstEnds.add,
    );
    await first.dispose();

    final reopened = SystemHifzSpeech(engine);
    final ends = <HifzSpeechEnd>[];
    expect(await reopened.prepare(), HifzSpeechSetup.ready);
    await reopened.start(onResult: (_, _) {}, onLevel: (_) {}, onEnd: ends.add);
    await notify('notifyStatus', 'listening');
    await notify('notifyStatus', 'doneNoResult');
    await error('error_audio_error');
    await tester.pump(const Duration(milliseconds: 200));
    expect(firstEnds, isEmpty);
    expect(ends, [HifzSpeechEnd.microphoneUnavailable]);
    await reopened.dispose();
  });
}
