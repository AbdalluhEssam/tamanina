import 'dart:math' as math;

import '../data/hifz_arabic.dart';
import '../data/hifz_lexicon.dart';

enum HifzWordState { hidden, correct, mistake }

enum _Op { match, merge, substitute, skip, extra }

class _Step {
  const _Step(this.op, this.word, this.heardFrom, this.heardTo, this.cost);

  final _Op op;

  /// Index of the (first) expected word, relative to the window start.
  final int word;
  final int heardFrom;
  final int heardTo;
  final double cost;
}

/// Follows a recitation against the words of a page.
///
/// The recognizer hands over everything it heard in the current listening
/// session each time its guess changes ([update]). The aligner lines those
/// words up with the expected ones from where the session began and settles
/// each word only once it is safe to:
///
/// * a word is revealed when it matches, apart from the last word heard so far
///   unless it is an exact match, since the recognizer may still change it;
/// * a word is marked wrong when a different word was said in its place, or it
///   was skipped, and the recitation has moved on past it;
/// * nothing a recognizer adds or repeats is held against the reciter, and a
///   settled word is never taken back.
class HifzAligner {
  HifzAligner(
    this.words, {
    this.strict = false,
    this.forgiveShortSkips = true,
    List<int> basmalaBefore = const [],
  }) : _basmalaBefore = basmalaBefore.toSet(),
       states = List.filled(words.length, HifzWordState.hidden);

  final List<HifzWord> words;

  /// Halves how far a heard word may differ from the expected one.
  bool strict;

  /// A short word (up to two letters) that recognizers often drop is not held
  /// against the reciter when the words around it were recited.
  bool forgiveShortSkips;

  final Set<int> _basmalaBefore;
  final List<HifzWordState> states;

  /// What was heard in place of a word marked wrong, when anything was.
  final Map<int, String> heardInstead = {};

  /// Words that were wrong at least once, or shown by a hint.
  final Set<int> stumbled = {};

  /// Words revealed by a hint rather than recited.
  final Set<int> assisted = {};

  /// Whether the basmala was heard at the start of a surah.
  bool basmalaHeard = false;

  /// True when most of what was heard has nothing to do with the words ahead,
  /// as when a different verse is recited. Nothing is marked in that case.
  bool offTrack = false;

  int _cursor = 0;

  /// Where this listening session began, and where its alignment starts now.
  /// The start moves forward as words settle, so a long session is not
  /// re-aligned from its first word on every partial result.
  int _baseStart = 0;
  int _sessionStart = 0;

  /// Words of the session's text that lie before [_sessionStart].
  int _consumed = 0;

  static const _basmala = ['بسم', 'الله', 'الرحمن', 'الرحيم'];
  static const _maxSkips = 3;
  static const _band = 24;
  static const _anchorMargin = 8;

  int get total => words.length;
  int get resolved => states.where((s) => s != HifzWordState.hidden).length;
  bool get complete => resolved == total;

  /// Words recited correctly the first time.
  int get recitedWell => states.indexed
      .where((e) => e.$2 == HifzWordState.correct && !stumbled.contains(e.$1))
      .length;

  double get accuracy => total == 0 ? 0 : recitedWell / total;

  List<int> get mistakes => [
    for (final (i, state) in states.indexed)
      if (state == HifzWordState.mistake) i,
  ];

  /// The word the reciter should say next: the first hidden word from the
  /// current position, wrapping to the start of the page.
  int? get next {
    for (var i = _cursor; i < total; i++) {
      if (states[i] == HifzWordState.hidden) return i;
    }
    for (var i = 0; i < math.min(_cursor, total); i++) {
      if (states[i] == HifzWordState.hidden) return i;
    }
    return null;
  }

  /// Starts a listening session at the next unsaid word.
  void beginSession() {
    _baseStart = _sessionStart = next ?? _cursor;
    _consumed = 0;
    offTrack = false;
  }

  /// Moves the position, for "start from here" or retrying a word.
  void moveTo(int index) {
    _cursor = index.clamp(0, math.max(0, total - 1));
    _baseStart = _sessionStart = _cursor;
    _consumed = 0;
  }

  /// Hides [index] again so it can be recited once more.
  void retry(int index) {
    states[index] = HifzWordState.hidden;
    heardInstead.remove(index);
    moveTo(index);
  }

  /// The reciter says they recited [index] correctly.
  void accept(int index) {
    states[index] = HifzWordState.correct;
    heardInstead.remove(index);
    stumbled.remove(index);
    assisted.remove(index);
  }

  /// Shows [index] because the reciter asked for help.
  void reveal(int index) {
    states[index] = HifzWordState.correct;
    heardInstead.remove(index);
    stumbled.add(index);
    assisted.add(index);
    if (index >= _cursor) _cursor = index + 1;
  }

  void reset() {
    states.fillRange(0, total, HifzWordState.hidden);
    heardInstead.clear();
    stumbled.clear();
    assisted.clear();
    basmalaHeard = false;
    _cursor = 0;
    _baseStart = _sessionStart = 0;
    _consumed = 0;
  }

  /// Takes what the recognizer heard in this session (all of it, every time)
  /// and returns the indexes of the words whose state changed. [isFinal] means
  /// the recognizer will not change its mind about this text any more.
  Set<int> update(Iterable<String> heardText, {bool isFinal = false}) {
    final prepared = _prepare([
      for (final text in heardText) ...HifzArabic.tokens(text),
    ]);
    if (_consumed > prepared.length) {
      // The recognizer rewrote its text to something shorter: start over from
      // the beginning of the session. Settled words stay settled.
      _consumed = 0;
      _sessionStart = _baseStart;
    }
    final heard = prepared.sublist(_consumed);
    final start = _sessionStart;
    if (heard.isEmpty || start >= total) return const {};

    final steps = _align(start, heard);
    final matched = steps
        .where((step) => step.op == _Op.match || step.op == _Op.merge)
        .fold<int>(0, (sum, step) => sum + step.heardTo - step.heardFrom);
    offTrack = heard.length >= 4 && matched < heard.length * 0.34;
    if (offTrack) return const {};
    final changed = <int>{};
    final skipped = <int>[];
    var settledTo = start;
    var heardTo = 0;
    // The latest settled step that is far enough from the end of the text to
    // be safe from the recognizer changing its mind.
    int? anchorWord;
    var anchorHeard = 0;

    void settle(_Step step) {
      final first = start + step.word;
      switch (step.op) {
        case _Op.match:
          changed.addAll(_mark(first, HifzWordState.correct));
        case _Op.merge:
          changed
            ..addAll(_mark(first, HifzWordState.correct))
            ..addAll(_mark(first + 1, HifzWordState.correct));
        case _Op.substitute:
          changed.addAll(
            _mark(
              first,
              HifzWordState.mistake,
              heard: heard.sublist(step.heardFrom, step.heardTo).join(' '),
            ),
          );
        case _Op.skip || _Op.extra:
          break;
      }
      settledTo = first + (step.op == _Op.merge ? 2 : 1);
      heardTo = step.heardTo;
      if (step.heardTo + _anchorMargin <= heard.length) {
        anchorWord = settledTo;
        anchorHeard = step.heardTo;
      }
    }

    for (final step in steps) {
      if (step.op == _Op.extra) continue;
      if (step.op == _Op.skip) {
        skipped.add(start + step.word);
        continue;
      }
      final usesLast = step.heardTo == heard.length;
      // The recognizer may still be changing the last word it heard.
      final steady =
          isFinal || !usesLast || (step.op == _Op.match && step.cost <= 0.03);
      if (!steady) break;
      for (final index in skipped) {
        final forgive =
            forgiveShortSkips && !strict && words[index].skeleton.length <= 2;
        changed.addAll(
          _mark(index, forgive ? HifzWordState.correct : HifzWordState.mistake),
        );
      }
      skipped.clear();
      settle(step);
    }

    // When the recognizer is done, one more word heard after the last match is
    // taken as the word said instead of the next one, unless it only repeats
    // a word already said or is too short to mean anything.
    if (isFinal && heardTo < heard.length && settledTo < total) {
      final extra = heard[heardTo];
      final recent = [
        for (var i = math.max(start, settledTo - 3); i < settledTo; i++)
          words[i].skeleton,
      ];
      final repeats = recent.any(
        (word) => HifzArabic.sameWord(word, extra, strict: strict),
      );
      if (extra.length >= 3 &&
          !repeats &&
          states[settledTo] == HifzWordState.hidden) {
        changed.addAll(_mark(settledTo, HifzWordState.mistake, heard: extra));
        settledTo++;
      }
    }

    if (settledTo > _cursor) _cursor = math.min(settledTo, total);
    final anchor = anchorWord;
    if (anchor != null && !isFinal) {
      _sessionStart = anchor;
      _consumed += anchorHeard;
    }
    return changed;
  }

  Set<int> _mark(int index, HifzWordState state, {String? heard}) {
    if (index >= total) return const {};
    final current = states[index];
    if (state == HifzWordState.mistake) {
      // A word already recited correctly stays correct.
      if (current == HifzWordState.correct) return const {};
      stumbled.add(index);
      final before = heardInstead[index];
      if (heard != null) {
        heardInstead[index] = heard;
      } else {
        heardInstead.remove(index);
      }
      if (current == HifzWordState.mistake && before == heard) return const {};
      states[index] = state;
      return {index};
    }
    if (current == state) return const {};
    states[index] = state;
    heardInstead.remove(index);
    return {index};
  }

  List<String> _prepare(List<String> tokens) {
    var heard = tokens;
    // "أعوذ بالله من الشيطان الرجيم" before the recitation.
    if (heard.isNotEmpty && heard.first == 'اعوذ') {
      final end = heard.indexOf('الرجيم');
      if (end >= 0 && end < 7) heard = heard.sublist(end + 1);
    }
    // The basmala is said before a surah but is not one of its words.
    if (_basmalaBefore.any(
      (index) => index >= _baseStart && index < _baseStart + heard.length + 6,
    )) {
      for (var i = 0; i + _basmala.length <= heard.length; i++) {
        var all = true;
        for (var k = 0; k < _basmala.length && all; k++) {
          all = HifzArabic.sameWord(_basmala[k], heard[i + k]);
        }
        if (all) {
          basmalaHeard = true;
          heard = [
            ...heard.sublist(0, i),
            ...heard.sublist(i + _basmala.length),
          ];
          break;
        }
      }
    }
    return heard;
  }

  // --- alignment ----------------------------------------------------------

  static const _insertCost = 0.8;
  static const _substituteCost = 1.0;
  static const _skipCost = 0.9;

  /// [cap] limits the allowance: two words fused into one heard word may
  /// differ only by weak letters, or a short word could vanish unnoticed.
  double? _matchCost(
    String expected,
    bool exact,
    String got, {
    double cap = double.infinity,
  }) {
    final allowed = math.min(
      cap,
      HifzArabic.tolerance(expected, strict: strict) * (exact ? 1 : 1.4),
    );
    if ((expected.length - got.length).abs() * 0.4 > allowed) return null;
    final d = HifzArabic.distance(expected, got);
    if (d > allowed) return null;
    return 0.02 + (allowed == 0 ? 0 : 0.1 * d / allowed);
  }

  /// Lines [heard] up with the words from [start] by edit distance: words can
  /// match, be replaced, be skipped, or be extra, and a heard word may cover
  /// two expected ones or the other way round.
  List<_Step> _align(int start, List<String> heard) {
    final m = heard.length;
    final n = math.min(total - start, m + 10);
    final width = m + 1;
    final cost = List<double>.filled((n + 1) * width, double.infinity);
    final run = List<int>.filled((n + 1) * width, 0);
    final from = List<int>.filled((n + 1) * width, -1);
    final how = List<_Op?>.filled((n + 1) * width, null);

    int at(int i, int j) => i * width + j;

    void relax(int i, int j, int pi, int pj, double c, _Op op, int r) {
      final value = cost[at(pi, pj)] + c;
      final index = at(i, j);
      if (value < cost[index] - 1e-9 ||
          (value < cost[index] + 1e-9 && op == _Op.match)) {
        cost[index] = value;
        from[index] = at(pi, pj);
        how[index] = op;
        run[index] = r;
      }
    }

    cost[0] = 0;
    for (var i = 0; i <= n; i++) {
      // A recitation stays close to the diagonal; this keeps long sessions
      // cheap to re-align on every partial result.
      for (var j = math.max(0, i - _band); j <= math.min(m, i + _band); j++) {
        if (i == 0 && j == 0) continue;
        if (j > 0) {
          final token = heard[j - 1];
          relax(
            i,
            j,
            i,
            j - 1,
            token.length <= 2 ? 0.3 : _insertCost,
            _Op.extra,
            0,
          );
        }
        if (i > 0) {
          final word = words[start + i - 1];
          final skipRun = run[at(i - 1, j)] + 1;
          if (skipRun <= _maxSkips && cost[at(i - 1, j)].isFinite) {
            final c = word.skeleton.length <= 2 ? 0.4 : _skipCost;
            relax(i, j, i - 1, j, c, _Op.skip, skipRun);
          }
          if (j > 0) {
            relax(i, j, i - 1, j - 1, _substituteCost, _Op.substitute, 0);
            for (var k = 1; k <= 3 && j - k >= 0; k++) {
              final got = heard.sublist(j - k, j).join();
              final match = _matchCost(word.skeleton, word.exact, got);
              if (match != null) {
                relax(i, j, i - 1, j - k, match, _Op.match, 0);
              }
            }
            if (i > 1) {
              final first = words[start + i - 2];
              final match = _matchCost(
                first.skeleton + word.skeleton,
                first.exact && word.exact,
                heard[j - 1],
                cap: 0.85,
              );
              if (match != null) {
                relax(i, j, i - 2, j - 1, match, _Op.merge, 0);
              }
            }
          }
        }
      }
    }

    var bestI = 0;
    var best = double.infinity;
    for (var i = 0; i <= n; i++) {
      final c = cost[at(i, m)];
      if (c < best - 1e-9 || (c < best + 1e-9 && i > bestI)) {
        best = c;
        bestI = i;
      }
    }

    final steps = <_Step>[];
    var index = at(bestI, m);
    while (index > 0) {
      final op = how[index]!;
      final previous = from[index];
      final j = index % width;
      final pi = previous ~/ width, pj = previous % width;
      steps.add(_Step(op, pi, pj, j, cost[index] - cost[previous]));
      index = previous;
    }
    return steps.reversed.toList();
  }
}
