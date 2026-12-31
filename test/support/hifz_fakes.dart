import 'dart:async';

import 'package:tamanina/features/hifz/data/hifz_audio.dart';
import 'package:tamanina/features/hifz/data/hifz_lexicon.dart';
import 'package:tamanina/features/hifz/data/hifz_speech.dart';

class FakeSpeech implements HifzSpeech {
  HifzSpeechSetup setup = HifzSpeechSetup.ready;
  void Function(String, bool)? _onResult;
  void Function(HifzSpeechEnd)? _onEnd;
  int starts = 0;
  int cancels = 0;

  bool get active => _onEnd != null;

  void say(String text, {bool isFinal = false}) =>
      _onResult?.call(text, isFinal);

  /// The recognizer gives up, as Android does after a silence.
  void end([HifzSpeechEnd end = HifzSpeechEnd.done]) {
    final callback = _onEnd;
    _onEnd = null;
    callback?.call(end);
  }

  @override
  Future<HifzSpeechSetup> prepare() async => setup;

  @override
  Future<void> start({
    required void Function(String text, bool isFinal) onResult,
    required void Function(double level) onLevel,
    required void Function(HifzSpeechEnd end) onEnd,
  }) async {
    starts++;
    _onResult = onResult;
    _onEnd = onEnd;
  }

  @override
  Future<void> stop() async => scheduleMicrotask(end);

  @override
  Future<void> cancel() async {
    cancels++;
    _onResult = null;
    _onEnd = null;
  }

  @override
  String? get lastError => null;

  @override
  bool get onDevice => false;

  @override
  Future<void> dispose() => cancel();
}

class FakeAudio implements HifzClipPlayer {
  final played = <String>[];
  final prepared = <String>[];
  bool fail = false;

  @override
  Future<HifzClip> playWord(HifzWord word) async {
    if (fail) throw const HifzAudioUnavailable();
    played.add(word.key);
    return HifzClip.word;
  }

  @override
  void prepare(Iterable<HifzWord> words) =>
      prepared.addAll(words.map((word) => word.key));

  @override
  Future<void> playVerse(int surah, int ayah) async {}

  @override
  Future<void> stop() async {}

  @override
  Future<void> dispose() async {}
}
