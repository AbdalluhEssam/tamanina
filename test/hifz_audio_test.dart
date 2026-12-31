import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:just_audio/just_audio.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tamanina/features/hifz/data/hifz_audio.dart';
import 'package:tamanina/features/hifz/data/hifz_lexicon.dart';

class _Player extends Mock implements AudioPlayer {}

void main() {
  late Directory cache;
  final words = HifzLexicon.parse(
    File('assets/data/hifz_words.txt').readAsStringSync(),
  ).page(1).words;

  setUp(() async => cache = await Directory.systemTemp.createTemp('words'));
  tearDown(() => cache.delete(recursive: true));

  HifzAudio audio(FutureOr<http.Response> Function(http.Request) answer) =>
      HifzAudio(
        player: _Player(),
        client: MockClient((request) async => answer(request)),
        cache: cache,
      );

  test('a prepared word is played from disk without another request', () async {
    var requests = 0;
    final player = audio((_) {
      requests++;
      return http.Response.bytes([1, 2, 3], 200);
    });
    player.prepare(words.take(2));
    for (var i = 0; i < 200 && requests < 2; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    expect(requests, 2);
    final file = await player.wordFile(words.first);
    expect(await file.readAsBytes(), [1, 2, 3]);
    expect(requests, 2);
  });

  test('asking for a word that is on its way shares the download', () async {
    var requests = 0;
    final gate = Completer<void>();
    final player = audio((_) async {
      requests++;
      await gate.future;
      return http.Response.bytes([1], 200);
    });
    player.prepare([words.first]);
    final asked = player.wordFile(words.first);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    gate.complete();
    await asked;
    expect(requests, 1);
  });

  test('a failed preparation is silent and can be tried again', () async {
    var fail = true;
    final player = audio(
      (_) => fail ? http.Response('', 503) : http.Response.bytes([1], 200),
    );
    player.prepare([words.first]);
    await Future<void>.delayed(const Duration(milliseconds: 40));
    fail = false;
    expect(await (await player.wordFile(words.first)).length(), 1);
  });
}
