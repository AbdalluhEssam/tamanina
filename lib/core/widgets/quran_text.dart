import 'package:flutter/widgets.dart';

/// Only signs set apart by a space. The small seen inside يَبْصُۜطُ and بَصْۜطَةً is
/// part of its word, which must stay in one piece to join its letters.
final _pauses = RegExp('[\u00A0 ][\u06D6-\u06DC]+');

/// Quran [text] with its pause signs near the words they belong to.
///
/// Amiri and Noto Naskh draw these signs more than an em above the letters,
/// over the line before. Scheherazade New draws the same signs at their height.
TextSpan quranSpan(String text, {TextStyle? style}) {
  final children = <TextSpan>[];
  var end = 0;
  for (final pause in _pauses.allMatches(text)) {
    if (pause.start > end) {
      children.add(TextSpan(text: text.substring(end, pause.start)));
    }
    children.add(
      TextSpan(
        text: pause.group(0),
        style: const TextStyle(fontFamily: 'Scheherazade New'),
      ),
    );
    end = pause.end;
  }
  if (children.isEmpty) return TextSpan(text: text, style: style);
  if (end < text.length) children.add(TextSpan(text: text.substring(end)));
  return TextSpan(style: style, children: children);
}
