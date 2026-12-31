import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tamanina/features/hifz/data/hifz_lexicon.dart';
import 'package:tamanina/features/hifz/data/hifz_progress_store.dart';
import 'package:tamanina/features/hifz/data/hifz_speech.dart';
import 'package:tamanina/features/hifz/domain/hifz_aligner.dart';
import 'package:tamanina/features/hifz/ui/cubit/hifz_cubit.dart';
import 'package:tamanina/features/hifz/ui/cubit/hifz_state.dart';

import 'support/hifz_fakes.dart';

Future<void> _pump() => Future<void>.delayed(const Duration(milliseconds: 20));

void main() {
  late FakeSpeech speech;
  late FakeAudio audio;
  late HifzCubit cubit;
  late HifzStore store;
  final lexicon = HifzLexicon.parse(
    File('assets/data/hifz_words.txt').readAsStringSync(),
  );
  var stopped = 0;

  Future<HifzCubit> open({int page = 1}) async {
    SharedPreferences.setMockInitialValues({'hifz_mic_explained': true});
    store = await HifzStore.open();
    speech = FakeSpeech();
    audio = FakeAudio();
    stopped = 0;
    cubit = HifzCubit(
      speech: speech,
      audio: audio,
      store: store,
      page: page,
      lexicon: () async => lexicon,
      stopRecitation: () async => stopped++,
      restartDelay: Duration.zero,
    );
    await cubit.load();
    return cubit;
  }

  tearDown(() async => cubit.close());

  List<String> page1Words() => [
    for (final w in lexicon.page(1).words) ...w.tokens,
  ];

  test('loads a page with every word hidden', () async {
    await open();
    expect(cubit.state.phase, HifzPhase.idle);
    expect(cubit.state.total, 29);
    expect(cubit.state.states, everyElement(HifzWordState.hidden));
    expect(cubit.state.next, 0);
  });

  test('listening reveals the words that are recited', () async {
    await open();
    await cubit.start();
    expect(cubit.state.phase, HifzPhase.listening);
    expect(stopped, 1, reason: 'the recitation player must be stopped first');
    speech.say(page1Words().take(6).join(' '));
    expect(cubit.state.resolved, 6, reason: 'exact words show at once');
    // A near match as the last word may still change, so it waits.
    speech.say('${page1Words().take(6).join(' ')} رب');
    speech.say('${page1Words().take(7).join(' ')} العلمين');
    expect(cubit.state.resolved, 7);
    speech.say(page1Words().take(8).join(' '));
    expect(cubit.state.resolved, 8);
    expect(cubit.state.next, 8);
  });

  test('stopping keeps what the recognizer says in its final result', () async {
    await open();
    await cubit.start();
    speech.say(page1Words().take(4).join(' '));
    // The final result arrives after stop() is called.
    final stopping = cubit.stop();
    speech.say(page1Words().take(5).join(' '), isFinal: true);
    await stopping;
    expect(cubit.state.phase, HifzPhase.idle);
    expect(cubit.state.resolved, 5);
  });

  test(
    'a recognizer session that ends is restarted from the next word',
    () async {
      await open();
      await cubit.start();
      speech.say(page1Words().take(5).join(' '), isFinal: true);
      speech.end();
      await _pump();
      expect(speech.starts, 2);
      expect(cubit.state.phase, HifzPhase.listening);
      // The new session only holds the words said after the restart.
      speech.say(page1Words().skip(4).take(4).join(' '), isFinal: true);
      expect(cubit.state.resolved, 8);
      expect(
        cubit.state.states.sublist(0, 8),
        everyElement(HifzWordState.correct),
      );
    },
  );

  test('reciting the whole page finishes it and saves the result', () async {
    await open();
    await cubit.start();
    speech.say(page1Words().join(' '), isFinal: true);
    await _pump();
    expect(cubit.state.summary, isNotNull);
    expect(cubit.state.summary!.accuracy, 1);
    expect(cubit.state.phase, HifzPhase.idle);
    expect(store.record(1)!.best, 1);
    expect(store.record(1)!.attempts, 1);
  });

  test('wrong and skipped words end up in the summary', () async {
    await open();
    await cubit.start();
    final heard = page1Words()..[5] = 'الشكر';
    heard.removeAt(7);
    speech.say(heard.join(' '), isFinal: true);
    await _pump();
    final summary = cubit.state.summary!;
    expect(summary.mistakes, [5, 7]);
    expect(summary.recitedWell, 27);
    expect(cubit.state.heardInstead[5], 'الشكر');
    expect(store.record(1)!.last, closeTo(27 / 29, 1e-9));
  });

  test('listening gives up after several silent sessions', () async {
    await open();
    await cubit.start();
    for (var i = 0; i < 3; i++) {
      speech.end();
      await _pump();
    }
    expect(cubit.state.phase, HifzPhase.idle);
    expect(cubit.state.problem, HifzProblem.silence);
  });

  test('a refused permission is reported and nothing is listening', () async {
    await open();
    speech.setup = HifzSpeechSetup.denied;
    await cubit.start();
    expect(cubit.state.phase, HifzPhase.idle);
    expect(cubit.state.problem, HifzProblem.denied);
    expect(speech.active, isFalse);
  });

  test(
    'stopping while the permission dialog is open does not start listening',
    () async {
      await open();
      final starting = cubit.start();
      await cubit.stop();
      await starting;
      expect(speech.starts, 0);
      expect(cubit.state.phase, isNot(HifzPhase.listening));
    },
  );

  test('playing a word pauses listening and resumes after', () async {
    await open();
    await cubit.start();
    speech.say(page1Words().take(4).join(' '), isFinal: true);
    await cubit.play(lexicon.page(1).words[2]);
    await _pump();
    expect(audio.played, ['1:1:3']);
    expect(cubit.state.phase, HifzPhase.listening);
    expect(cubit.state.playing, isNull);
    expect(speech.starts, 2);
  });

  test('an unavailable recording is reported', () async {
    await open();
    audio.fail = true;
    await cubit.play(lexicon.page(1).words[0]);
    expect(cubit.state.problem, HifzProblem.audioUnavailable);
  });

  test('a hint shows a letter first and the word second', () async {
    await open();
    await cubit.hint();
    expect(cubit.state.hint, 0);
    expect(cubit.state.states[0], HifzWordState.hidden);
    await cubit.hint();
    expect(cubit.state.states[0], HifzWordState.correct);
    expect(cubit.state.assisted, {0});
    expect(cubit.state.hint, isNull);
  });

  test(
    'a wrong word is corrected on screen and its audio made ready',
    () async {
      await open();
      await cubit.start();
      final said = [
        ...page1Words().take(4),
        'كتاب',
        ...page1Words().skip(5).take(4),
      ];
      speech.say(said.join(' '), isFinal: true);
      expect(cubit.state.states[4], HifzWordState.mistake);
      expect(cubit.state.correction, 4);
      expect(audio.prepared, ['1:2:1'], reason: 'the clip of the wrong word');
      expect(audio.played, isEmpty, reason: 'reading aloud is off by default');

      await cubit.accept(4);
      expect(cubit.state.correction, isNull);
    },
  );

  test('a wrong word is recited at once when that is switched on', () async {
    await open();
    await cubit.setCorrectAloud(true);
    await cubit.start();
    final said = [
      ...page1Words().take(4),
      'كتاب',
      ...page1Words().skip(5).take(4),
    ];
    speech.say(said.join(' '), isFinal: true);
    await _pump();
    expect(audio.played, ['1:2:1']);
    expect(cubit.state.phase, HifzPhase.listening, reason: 'it goes on after');
    expect(speech.starts, 2);
  });

  test('retry hides a wrong word and listening continues there', () async {
    await open();
    await cubit.start();
    final heard = page1Words()..[5] = 'الشكر';
    speech.say(heard.take(9).join(' '), isFinal: true);
    expect(cubit.state.states[5], HifzWordState.mistake);
    await cubit.retry(5);
    expect(cubit.state.states[5], HifzWordState.hidden);
    expect(cubit.state.next, 5);
    await _pump();
    speech.say('${page1Words()[5]} ${page1Words()[6]}', isFinal: true);
    expect(cubit.state.states[5], HifzWordState.correct);
  });

  test('moving to another page loads it and stops listening', () async {
    await open();
    await cubit.start();
    await cubit.load(2);
    expect(cubit.state.page, 2);
    expect(cubit.state.phase, HifzPhase.idle);
    expect(store.lastPage, 2);
  });
}
