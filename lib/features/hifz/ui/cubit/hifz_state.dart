import 'package:flutter/foundation.dart';

import '../../data/hifz_lexicon.dart';
import '../../data/hifz_progress_store.dart';
import '../../domain/hifz_aligner.dart';

enum HifzPhase {
  /// The page is being prepared.
  loading,

  /// Waiting; the page is hidden and nothing is being heard.
  idle,

  /// Asking for permission and starting the recognizer.
  preparing,

  /// Listening to the recitation.
  listening,
}

/// Something that stopped the recitation or needs the reciter's attention.
enum HifzProblem {
  loadFailed,

  /// The microphone or speech recognition permission was refused.
  denied,

  /// The device has no speech recognition service.
  unavailable,

  /// The recognizer has no Arabic.
  noArabic,

  /// The recognizer failed several times in a row.
  recognizerFailed,

  /// The recognizer could not open an audio input.
  microphoneUnavailable,

  /// The system speech service reported a connection error.
  networkUnavailable,

  /// Nothing was heard for several sessions in a row, so listening stopped.
  silence,

  /// A recording of a word or verse could not be played.
  audioUnavailable,
}

@immutable
class HifzSummary {
  const HifzSummary({
    required this.page,
    required this.accuracy,
    required this.total,
    required this.recitedWell,
    required this.mistakes,
    required this.assisted,
    required this.record,
    required this.improved,
  });

  final int page;
  final double accuracy;
  final int total;
  final int recitedWell;
  final List<int> mistakes;
  final int assisted;
  final HifzPageRecord record;

  /// True when this is the best result for the page so far, and not the first.
  final bool improved;
}

@immutable
class HifzState {
  const HifzState({
    required this.page,
    this.phase = HifzPhase.loading,
    this.content,
    this.states = const [],
    this.next,
    this.hint,
    this.stumbled = const {},
    this.assisted = const {},
    this.heardInstead = const {},
    this.heard = '',
    this.level = 0,
    this.basmalaHeard = false,
    this.offTrack = false,
    this.problem,
    this.summary,
    this.playing,
    this.correction,
    this.strict = false,
    this.showHeard = false,
    this.correctAloud = false,
    this.previous,
  });

  final int page;
  final HifzPhase phase;
  final HifzPageContent? content;
  final List<HifzWordState> states;

  /// The word to say next.
  final int? next;

  /// The word showing its first letter as a hint.
  final int? hint;
  final Set<int> stumbled;
  final Set<int> assisted;
  final Map<int, String> heardInstead;

  /// What the recognizer heard in the current session.
  final String heard;

  /// Loudness of the voice, 0..1.
  final double level;
  final bool basmalaHeard;

  /// What is being said does not match the words ahead.
  final bool offTrack;
  final HifzProblem? problem;

  /// Set when the whole page has been recited.
  final HifzSummary? summary;

  /// The word whose recording is playing.
  final int? playing;

  /// The latest word that was said wrong and has not been put right yet.
  final int? correction;
  final bool strict;
  final bool showHeard;

  /// Recite a wrong word correctly as soon as it is noticed.
  final bool correctAloud;

  /// How the page went before, if it was recited earlier.
  final HifzPageRecord? previous;

  bool get listening => phase == HifzPhase.listening;
  bool get busy => phase == HifzPhase.preparing || phase == HifzPhase.loading;
  bool get canRetrySpeech => switch (problem) {
    HifzProblem.recognizerFailed ||
    HifzProblem.microphoneUnavailable ||
    HifzProblem.networkUnavailable ||
    HifzProblem.noArabic ||
    HifzProblem.unavailable => true,
    _ => false,
  };
  int get total => states.length;
  int get resolved => states.where((s) => s != HifzWordState.hidden).length;
  double get progress => total == 0 ? 0 : resolved / total;

  HifzState copyWith({
    int? page,
    HifzPhase? phase,
    HifzPageContent? content,
    List<HifzWordState>? states,
    Object? next = _keep,
    Object? hint = _keep,
    Set<int>? stumbled,
    Set<int>? assisted,
    Map<int, String>? heardInstead,
    String? heard,
    double? level,
    bool? basmalaHeard,
    bool? offTrack,
    Object? problem = _keep,
    Object? summary = _keep,
    Object? playing = _keep,
    Object? correction = _keep,
    bool? strict,
    bool? showHeard,
    bool? correctAloud,
    Object? previous = _keep,
  }) => HifzState(
    page: page ?? this.page,
    phase: phase ?? this.phase,
    content: content ?? this.content,
    states: states ?? this.states,
    next: identical(next, _keep) ? this.next : next as int?,
    hint: identical(hint, _keep) ? this.hint : hint as int?,
    stumbled: stumbled ?? this.stumbled,
    assisted: assisted ?? this.assisted,
    heardInstead: heardInstead ?? this.heardInstead,
    heard: heard ?? this.heard,
    level: level ?? this.level,
    basmalaHeard: basmalaHeard ?? this.basmalaHeard,
    offTrack: offTrack ?? this.offTrack,
    problem: identical(problem, _keep) ? this.problem : problem as HifzProblem?,
    summary: identical(summary, _keep) ? this.summary : summary as HifzSummary?,
    playing: identical(playing, _keep) ? this.playing : playing as int?,
    correction: identical(correction, _keep)
        ? this.correction
        : correction as int?,
    strict: strict ?? this.strict,
    showHeard: showHeard ?? this.showHeard,
    correctAloud: correctAloud ?? this.correctAloud,
    previous: identical(previous, _keep)
        ? this.previous
        : previous as HifzPageRecord?,
  );

  static const _keep = Object();
}
