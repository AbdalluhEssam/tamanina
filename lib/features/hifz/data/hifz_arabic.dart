/// Arabic text helpers for comparing what the user said with the Mushaf.
///
/// Speech recognition returns modern, unvowelled spelling, so both sides are
/// reduced to the same bare letters before they are compared.
abstract final class HifzArabic {
  static final _marks = RegExp(
    r'[\u0610-\u061a\u064b-\u065f\u0670\u06d6-\u06ed\u0640\u08d3-\u08ff]',
  );
  static final _notLetters = RegExp(r'[^\u0621-\u064a]');

  /// Letters that recognizers add, drop or swap without the reciter having
  /// said anything different.
  static const weakLetters = {'ا', 'و', 'ي'};

  /// The bare letters of [text]: no vowel marks or Quranic signs, one form of
  /// alef, hamza carriers folded into their letters, ى as ي and ة as ه.
  static String normalize(String text) {
    final buffer = StringBuffer();
    for (final rune in text.replaceAll(_marks, '').runes) {
      switch (rune) {
        case 0x0623 || 0x0625 || 0x0622 || 0x0671 || 0x0672 || 0x0673:
          buffer.write('ا');
        case 0x0624:
          buffer.write('و');
        case 0x0626 || 0x0649 || 0x06cc:
          buffer.write('ي');
        case 0x0629:
          buffer.write('ه');
        case 0x06a9 || 0x06aa:
          buffer.write('ك');
        case 0x0621:
          break;
        default:
          buffer.writeCharCode(rune);
      }
    }
    return buffer.toString().replaceAll(_notLetters, '');
  }

  /// Words of [text] after [normalize]; words with no letters are dropped.
  static List<String> tokens(String text) => [
    for (final word in text.split(RegExp(r'[\s​-‏ ]+')))
      if (normalize(word) case final bare when bare.isNotEmpty) bare,
  ];

  /// True when [token] is a Quranic sign (pause mark, sajdah, …) rather than a
  /// word.
  static bool isMarkOnly(String token) => normalize(token).isEmpty;

  /// Edit distance between [a] and [b] where weak letters are cheap to insert,
  /// delete or swap among themselves (0.4) and everything else costs 1.
  static double distance(String a, String b) {
    if (a == b) return 0;
    final x = a.split('');
    final y = b.split('');
    double indel(String letter) => weakLetters.contains(letter) ? 0.4 : 1;
    double swap(String p, String q) {
      if (p == q) return 0;
      if (weakLetters.contains(p) && weakLetters.contains(q)) return 0.4;
      return 1;
    }

    var previous = List<double>.filled(y.length + 1, 0);
    for (var j = 1; j <= y.length; j++) {
      previous[j] = previous[j - 1] + indel(y[j - 1]);
    }
    for (var i = 1; i <= x.length; i++) {
      final current = List<double>.filled(y.length + 1, 0);
      current[0] = previous[0] + indel(x[i - 1]);
      for (var j = 1; j <= y.length; j++) {
        final replace = previous[j - 1] + swap(x[i - 1], y[j - 1]);
        final drop = previous[j] + indel(x[i - 1]);
        final add = current[j - 1] + indel(y[j - 1]);
        current[j] = [replace, drop, add].reduce((m, v) => v < m ? v : m);
      }
      previous = current;
    }
    return previous[y.length];
  }

  /// How far [heard] may differ from [expected] and still count as the same
  /// word. Short words must be near exact, because one letter changes them
  /// into another word. [strict] halves the allowance.
  static double tolerance(String expected, {bool strict = false}) {
    final length = expected.length;
    final lenient = switch (length) {
      <= 2 => 0.0,
      3 => 0.45,
      4 => 0.85,
      _ => 0.22 * length,
    };
    return strict ? lenient / 2 : lenient;
  }

  /// Whether [heard] is an acceptable rendering of [expected].
  static bool sameWord(String expected, String heard, {bool strict = false}) =>
      distance(expected, heard) <= tolerance(expected, strict: strict);
}
