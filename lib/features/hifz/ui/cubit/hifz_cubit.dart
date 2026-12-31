import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../quran/data/services/recitation_playback.dart';
import '../../../statistics/data/worship_activity.dart';
import '../../data/hifz_audio.dart';
import '../../data/hifz_lexicon.dart';
import '../../data/hifz_progress_store.dart';
import '../../data/hifz_speech.dart';
import '../../domain/hifz_aligner.dart';
import 'hifz_state.dart';

/// Runs a recitation test of one Mushaf page: it listens, follows the words
/// with [HifzAligner], and plays the right recitation of a word on request.
class HifzCubit extends Cubit<HifzState> {
  HifzCubit({
    required HifzSpeech speech,
    required HifzClipPlayer audio,
    required HifzStore store,
    required int page,
    Future<HifzLexicon> Function()? lexicon,
    Future<void> Function()? stopRecitation,
    this.restartDelay = const Duration(milliseconds: 300),
  }) : _speech = speech,
       _audio = audio,
       _store = store,
       _lexicon = lexicon ?? HifzLexicon.load,
       _stopRecitation = stopRecitation ?? RecitationPlayback.stopIfRunning,
       super(HifzState(page: page));

  final HifzSpeech _speech;
  final HifzClipPlayer _audio;
  final HifzStore _store;
  final Future<HifzLexicon> Function() _lexicon;
  final Future<void> Function() _stopRecitation;
  final Duration restartDelay;

  HifzAligner? _aligner;
  bool _wantListening = false;
  bool _inSession = false;
  String _text = '';
  int _silent = 0;
  int _failed = 0;
  int _generation = 0;
  int _startToken = 0;
  Completer<void>? _ended;

  /// Sessions in a row that heard nothing before listening stops by itself.
  static const _patience = 3;

  /// Whether the microphone explanation still has to be shown.
  bool get needsExplanation => !_store.explained;

  Future<void> markExplained() => _store.setExplained();

  // --- loading ------------------------------------------------------------

  Future<void> load([int? page]) async {
    final target = (page ?? state.page).clamp(1, 604);
    _startToken++;
    final generation = ++_generation;
    await _stopListening();
    await _audio.stop();
    if (isClosed || generation != _generation) return;
    emit(
      HifzState(
        page: target,
        strict: _store.strict,
        showHeard: _store.showHeard,
        correctAloud: _store.correctAloud,
        previous: _store.record(target),
      ),
    );
    try {
      final lexicon = await _lexicon();
      if (generation != _generation || isClosed) return;
      final content = lexicon.page(target);
      _aligner = HifzAligner(
        content.words,
        strict: _store.strict,
        basmalaBefore: content.basmalaBefore,
      );
      unawaited(_store.setLastPage(target));
      emit(_snapshot(phase: HifzPhase.idle, content: content));
    } catch (_) {
      if (generation == _generation && !isClosed) {
        emit(state.copyWith(problem: HifzProblem.loadFailed));
      }
    }
  }

  HifzState _snapshot({
    HifzPhase? phase,
    HifzPageContent? content,
    String? heard,
    Object? hint = _keepHint,
    Object? problem = _keepProblem,
    Object? summary = _keepSummary,
    Object? playing = _keepPlaying,
  }) {
    final aligner = _aligner!;
    return state.copyWith(
      correction: _latestMistake(aligner),
      phase: phase,
      content: content,
      states: List.of(aligner.states),
      next: aligner.next,
      hint: identical(hint, _keepHint)
          ? (state.hint != null &&
                    aligner.states[state.hint!] == HifzWordState.hidden
                ? state.hint
                : null)
          : hint,
      stumbled: Set.of(aligner.stumbled),
      assisted: Set.of(aligner.assisted),
      heardInstead: Map.of(aligner.heardInstead),
      heard: heard,
      basmalaHeard: aligner.basmalaHeard,
      offTrack: aligner.offTrack,
      problem: identical(problem, _keepProblem) ? state.problem : problem,
      summary: identical(summary, _keepSummary) ? state.summary : summary,
      playing: identical(playing, _keepPlaying) ? state.playing : playing,
    );
  }

  /// The mistake to correct now: a new one, or the last one until it is fixed.
  int? _latestMistake(HifzAligner aligner) {
    final before = state.states;
    int? latest;
    for (final index in aligner.mistakes) {
      if (index >= before.length || before[index] != HifzWordState.mistake) {
        latest = index;
      }
    }
    if (latest != null) return latest;
    final current = state.correction;
    return current != null && aligner.states[current] == HifzWordState.mistake
        ? current
        : null;
  }

  /// Gets the right reading of a new mistake ready, and recites it when the
  /// reciter asked to be corrected aloud.
  void _correct(int? before) {
    final index = state.correction;
    final content = state.content;
    if (index == null || index == before || content == null) return;
    final word = content.words[index];
    _audio.prepare([word]);
    if (state.correctAloud && state.phase == HifzPhase.listening) {
      unawaited(play(word));
    }
  }

  static const _keepHint = Object();
  static const _keepProblem = Object();
  static const _keepSummary = Object();
  static const _keepPlaying = Object();

  // --- listening ----------------------------------------------------------

  Future<void> toggle() => state.phase == HifzPhase.idle ? start() : stop();

  Future<void> start() async {
    final aligner = _aligner;
    if (aligner == null || state.phase != HifzPhase.idle) return;
    if (aligner.complete) return;
    final token = ++_startToken;
    emit(_snapshot(phase: HifzPhase.preparing, problem: null));
    // The microphone would hear the recitation and reveal words by itself.
    await _stopRecitation();
    await _audio.stop();
    if (isClosed || token != _startToken) return;
    final setup = await _speech.prepare();
    // Stopped, or the page changed, while waiting for the permission.
    if (isClosed || token != _startToken) return;
    if (setup != HifzSpeechSetup.ready) {
      emit(
        _snapshot(
          phase: HifzPhase.idle,
          problem: switch (setup) {
            HifzSpeechSetup.denied => HifzProblem.denied,
            HifzSpeechSetup.noArabic => HifzProblem.noArabic,
            _ => HifzProblem.unavailable,
          },
        ),
      );
      return;
    }
    _wantListening = true;
    _silent = 0;
    _failed = 0;
    aligner.beginSession();
    emit(_snapshot(phase: HifzPhase.listening, heard: ''));
    await _listen();
  }

  Future<void> stop() async {
    if (state.phase == HifzPhase.idle) return;
    _startToken++;
    await _stopListening();
    if (!isClosed && _aligner != null) {
      emit(_snapshot(phase: HifzPhase.idle));
    }
  }

  Future<void> _listen() async {
    _text = '';
    _inSession = true;
    _ended = Completer<void>();
    await _speech.start(
      onResult: _onResult,
      onLevel: (level) {
        if (!isClosed && state.listening) emit(state.copyWith(level: level));
      },
      onEnd: _onEnd,
    );
  }

  /// Ends the session and settles what was heard so far.
  Future<void> _stopListening() async {
    _wantListening = false;
    if (_inSession) {
      final ended = _ended;
      await _speech.stop();
      // The recognizer sends its final words after being stopped.
      await ended?.future.timeout(
        const Duration(milliseconds: 1500),
        onTimeout: _speech.cancel,
      );
      if (_ended == ended) _settle();
    }
  }

  void _settle() {
    _inSession = false;
    if (_text.isNotEmpty) {
      _aligner?.update([_text], isFinal: true);
      _text = '';
    }
  }

  void _onResult(String text, bool isFinal) {
    final aligner = _aligner;
    if (isClosed || aligner == null || !_inSession) return;
    _text = text;
    aligner.update([text], isFinal: isFinal);
    if (text.trim().isNotEmpty) {
      _silent = 0;
      _failed = 0;
    }
    if (aligner.complete) {
      unawaited(_complete());
      return;
    }
    final before = state.correction;
    emit(_snapshot(heard: text));
    _correct(before);
  }

  void _onEnd(HifzSpeechEnd end) {
    final signal = _ended;
    if (signal != null && !signal.isCompleted) signal.complete();
    if (isClosed || _aligner == null || !_inSession) return;
    final heardSomething = _text.trim().isNotEmpty;
    _settle();
    if (_aligner!.complete) {
      unawaited(_complete());
      return;
    }
    if (!_wantListening) {
      emit(_snapshot(phase: HifzPhase.idle));
      return;
    }
    final problem = switch (end) {
      HifzSpeechEnd.denied => HifzProblem.denied,
      HifzSpeechEnd.noArabic => HifzProblem.noArabic,
      HifzSpeechEnd.microphoneUnavailable => HifzProblem.microphoneUnavailable,
      HifzSpeechEnd.networkUnavailable => HifzProblem.networkUnavailable,
      _ => null,
    };
    if (problem != null) {
      _wantListening = false;
      emit(_snapshot(phase: HifzPhase.idle, problem: problem));
      return;
    }
    if (end == HifzSpeechEnd.error) {
      _failed++;
    } else if (!heardSomething) {
      _silent++;
    }
    if (_failed >= _patience || _silent >= _patience) {
      _wantListening = false;
      emit(
        _snapshot(
          phase: HifzPhase.idle,
          problem: _failed >= _patience
              ? HifzProblem.recognizerFailed
              : HifzProblem.silence,
        ),
      );
      return;
    }
    emit(_snapshot());
    unawaited(_restart());
  }

  Future<void> _restart() async {
    final generation = _generation;
    final token = _startToken;
    await Future<void>.delayed(restartDelay);
    if (isClosed ||
        !_wantListening ||
        generation != _generation ||
        token != _startToken ||
        !state.listening) {
      return;
    }
    if (_inSession) return;
    _aligner!.beginSession();
    await _listen();
  }

  Future<void> _complete() async {
    final aligner = _aligner!;
    final page = state.page;
    final generation = _generation;
    final token = _startToken;
    _wantListening = false;
    _inSession = false;
    _text = '';
    await _speech.cancel();
    if (isClosed || generation != _generation || token != _startToken) return;
    final before = _store.record(page);
    final record = await _store.save(page, aligner.accuracy);
    if (aligner.recitedWell > 0) {
      unawaited(WorshipLog.record(WorshipActivity.hifz).onError((_, _) {}));
    }
    if (isClosed || generation != _generation || token != _startToken) return;
    emit(
      _snapshot(
        phase: HifzPhase.idle,
        summary: HifzSummary(
          page: page,
          accuracy: aligner.accuracy,
          total: aligner.total,
          recitedWell: aligner.recitedWell,
          mistakes: aligner.mistakes,
          assisted: aligner.assisted.length,
          record: record,
          improved: before != null && aligner.accuracy > before.best,
        ),
      ).copyWith(previous: record),
    );
  }

  // --- actions on words ---------------------------------------------------

  /// Applies [change] to the aligner without letting a listening session see a
  /// half-finished state: the session is settled first and restarted after.
  Future<void> _edit(void Function(HifzAligner aligner) change) async {
    final aligner = _aligner;
    if (aligner == null) return;
    final resume = _wantListening && state.phase == HifzPhase.listening;
    if (resume) {
      await _speech.cancel();
      _settle();
    }
    change(aligner);
    emit(_snapshot(summary: null));
    if (aligner.complete) {
      await _complete();
    } else if (resume) {
      unawaited(_restart());
    }
  }

  /// Shows the first letter of the next word, then the word itself.
  Future<void> hint() async {
    final next = state.next;
    if (next == null) return;
    if (state.hint == next) {
      await _edit((a) => a.reveal(next));
    } else {
      emit(state.copyWith(hint: next));
    }
  }

  /// Shows every remaining word of the verse that is being recited.
  Future<void> revealVerse() async {
    final next = state.next;
    final content = state.content;
    if (next == null || content == null) return;
    final verse = content.verseAt(next);
    if (verse == null) return;
    await _edit((a) {
      for (final word in verse.words) {
        if (a.states[word.index] != HifzWordState.correct) a.reveal(word.index);
      }
    });
  }

  /// Shows one word on request; it counts as help.
  Future<void> showWord(int index) => _edit((a) => a.reveal(index));

  Future<void> retry(int index) => _edit((a) => a.retry(index));

  Future<void> accept(int index) => _edit((a) => a.accept(index));

  /// Continues from [index], leaving the words before it hidden.
  Future<void> startFrom(int index) => _edit((a) => a.moveTo(index));

  Future<void> reset() async {
    _startToken++;
    await _stopListening();
    _aligner?.reset();
    if (_aligner != null) {
      emit(_snapshot(phase: HifzPhase.idle, summary: null, problem: null));
    }
  }

  /// Plays the right recitation of [word]. Listening pauses meanwhile and goes
  /// on afterwards.
  Future<void> play(HifzWord word) async {
    final resume = _wantListening && state.phase == HifzPhase.listening;
    if (resume) {
      // Suppress any automatic restart while the correction clip is playing.
      emit(state.copyWith(phase: HifzPhase.preparing, level: 0));
      await _speech.cancel();
      _settle();
    }
    emit(_snapshot(playing: word.index));
    try {
      await _audio.playWord(word);
    } catch (_) {
      // No connection and no saved recitation.
      if (!isClosed) {
        emit(state.copyWith(problem: HifzProblem.audioUnavailable));
      }
    }
    if (isClosed) return;
    emit(_snapshot(playing: null, phase: resume ? HifzPhase.listening : null));
    if (resume && _wantListening) unawaited(_restart());
  }

  /// Gets the recording of [word] ready before it is asked for.
  void prepareWord(HifzWord word) => _audio.prepare([word]);

  Future<void> stopAudio() => _audio.stop();

  void dismissProblem() {
    if (state.problem != null) emit(state.copyWith(problem: null));
  }

  void dismissSummary() {
    if (state.summary != null) emit(state.copyWith(summary: null));
  }

  // --- settings -----------------------------------------------------------

  Future<void> setStrict(bool value) async {
    await _store.setStrict(value);
    _aligner?.strict = value;
    emit(state.copyWith(strict: value));
  }

  Future<void> setShowHeard(bool value) async {
    await _store.setShowHeard(value);
    emit(state.copyWith(showHeard: value));
  }

  Future<void> setCorrectAloud(bool value) async {
    await _store.setCorrectAloud(value);
    emit(state.copyWith(correctAloud: value));
  }

  @override
  Future<void> close() async {
    _wantListening = false;
    _generation++;
    await _speech.dispose();
    await _audio.dispose();
    return super.close();
  }
}
