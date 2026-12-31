import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../../../core/widgets/quran_text.dart';
import '../../../../core/widgets/tamanina_ui.dart';
import '../../data/hifz_lexicon.dart';
import '../../domain/hifz_aligner.dart';
import 'hifz_style.dart';
import 'hifz_word_chip.dart';

/// The page of the Mushaf with its words veiled: surah banners and verse
/// numbers stay in view, the words appear as they are recited.
class HifzPageText extends StatefulWidget {
  const HifzPageText({
    super.key,
    required this.content,
    required this.states,
    required this.palette,
    required this.textStyle,
    required this.listening,
    required this.onWordTap,
    this.next,
    this.hint,
    this.playing,
    this.basmalaHeard = false,
  });

  final HifzPageContent content;
  final List<HifzWordState> states;
  final HifzPalette palette;
  final TextStyle textStyle;
  final bool listening;
  final ValueChanged<HifzWord> onWordTap;
  final int? next;
  final int? hint;
  final int? playing;
  final bool basmalaHeard;

  @override
  State<HifzPageText> createState() => _HifzPageTextState();
}

class _HifzPageTextState extends State<HifzPageText>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );

  /// One key per word, so the page can scroll to the word being recited.
  late final List<GlobalKey> _keys = [
    for (var i = 0; i < widget.content.words.length; i++) GlobalKey(),
  ];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncPulse();
  }

  @override
  void didUpdateWidget(HifzPageText old) {
    super.didUpdateWidget(old);
    _syncPulse();
    final next = widget.next;
    if (next != null && next != old.next && widget.listening) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _follow(next));
    }
  }

  /// Scrolls just enough to keep the word being recited in the middle of the
  /// screen, and leaves the page alone while it is already there.
  void _follow(int index) {
    if (!mounted) return;
    final context = _keys[index].currentContext;
    final box = context?.findRenderObject();
    if (context == null || box == null) return;
    final viewport = RenderAbstractViewport.maybeOf(box);
    final scrollable = Scrollable.maybeOf(context);
    if (viewport == null || scrollable == null) return;
    final position = scrollable.position;
    final high = viewport.getOffsetToReveal(box, 0.15).offset;
    final low = viewport.getOffsetToReveal(box, 0.85).offset;
    if (position.pixels >= math.min(low, high) &&
        position.pixels <= math.max(low, high)) {
      return;
    }
    final target = viewport.getOffsetToReveal(box, 0.4).offset;
    final reduce = MediaQuery.disableAnimationsOf(this.context);
    final offset = target.clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if (reduce) {
      position.jumpTo(offset);
    } else {
      position.animateTo(
        offset,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _syncPulse() {
    final animate =
        widget.listening && !MediaQuery.disableAnimationsOf(context);
    if (animate && !_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    } else if (!animate && _pulse.isAnimating) {
      _pulse.animateTo(0, duration: const Duration(milliseconds: 200));
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  HifzLook _look(HifzWord word) {
    if (widget.playing == word.index) return HifzLook.playing;
    return switch (widget.states[word.index]) {
      HifzWordState.correct => HifzLook.revealed,
      HifzWordState.mistake => HifzLook.wrong,
      HifzWordState.hidden =>
        widget.hint == word.index
            ? HifzLook.hinted
            : widget.next == word.index
            ? HifzLook.next
            : HifzLook.veiled,
    };
  }

  _Layout? _layout;

  /// The lines of the page for [width], measured once per size.
  _Layout _layoutFor(double width, TextScaler scaler) {
    final style = widget.textStyle;
    final current = _layout;
    if (current != null &&
        current.width == width &&
        current.content == widget.content &&
        current.style == style &&
        current.scaler == scaler) {
      return current;
    }
    return _layout = _Layout.measure(
      content: widget.content,
      style: style,
      markerStyle: _markerStyle(),
      width: width,
      scaler: scaler,
    );
  }

  TextStyle _markerStyle() => widget.textStyle.copyWith(
    fontFamily: 'Amiri',
    color: widget.palette.gold,
    fontWeight: FontWeight.bold,
  );

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final style = widget.textStyle;
    final scaler = MediaQuery.textScalerOf(context);
    final centered = widget.content.page <= 2;
    final marker = _markerStyle();
    // Words and verse numbers are Arabic whatever the language of the app, and
    // the line layout below is right to left.
    return Directionality(
      textDirection: TextDirection.rtl,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final layout = _layoutFor(constraints.maxWidth, scaler);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (index, section)
                  in widget.content.sections.indexed) ...[
                if (section.startsSurah) _Banner(section: section, palette: p),
                if (section.hasBasmala)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: AnimatedOpacity(
                      opacity: widget.basmalaHeard ? 1 : .55,
                      duration: const Duration(milliseconds: 400),
                      child: Text(
                        'بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ',
                        textAlign: TextAlign.center,
                        style: style.copyWith(color: p.ink),
                      ),
                    ),
                  ),
                for (final (lineIndex, line) in layout.sections[index].indexed)
                  _line(
                    context,
                    layout,
                    line,
                    last: lineIndex == layout.sections[index].length - 1,
                    centered: centered,
                    style: style,
                    marker: marker,
                  ),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _line(
    BuildContext context,
    _Layout layout,
    List<_Atom> line, {
    required bool last,
    required bool centered,
    required TextStyle style,
    required TextStyle marker,
  }) {
    final children = <Widget>[
      for (final atom in line)
        SizedBox(
          width: atom.width,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (atom.word case final word?)
                HifzWordChip(
                  key: _keys[word.index],
                  word: word,
                  look: _look(word),
                  palette: widget.palette,
                  style: style,
                  pulse: widget.next == word.index ? _pulse : null,
                  onTap: () => widget.onWordTap(word),
                ),
              if (atom.verse case final verse?) ...[
                SizedBox(width: layout.gap),
                Text(
                  '﴿${arabicDigits(verse)}﴾',
                  style: marker.copyWith(height: style.height),
                ),
              ],
            ],
          ),
        ),
    ];
    return Padding(
      padding: EdgeInsets.zero,
      child: Row(
        mainAxisAlignment: centered
            ? MainAxisAlignment.center
            : last
            ? MainAxisAlignment.start
            : MainAxisAlignment.spaceBetween,
        spacing: last || centered ? layout.gap : 0,
        children: children,
      ),
    );
  }
}

/// A word, with the verse number after it when it ends its verse.
class _Atom {
  const _Atom(this.word, this.verse, this.width);

  final HifzWord? word;
  final int? verse;
  final double width;
}

/// The page broken into justified lines. Measuring the words here, instead of
/// letting a paragraph flow them, keeps every word a real widget (rich text
/// puts inline widgets in the wrong order in right-to-left text).
class _Layout {
  _Layout._({
    required this.content,
    required this.style,
    required this.scaler,
    required this.width,
    required this.gap,
    required this.sections,
  });

  final HifzPageContent content;
  final TextStyle style;
  final TextScaler scaler;
  final double width;
  final double gap;
  final List<List<List<_Atom>>> sections;

  static double _measure(String text, TextStyle style, TextScaler scaler) {
    final painter = TextPainter(
      text: quranSpan(text, style: style.copyWith(height: 1)),
      textDirection: TextDirection.rtl,
      textScaler: scaler,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }

  factory _Layout.measure({
    required HifzPageContent content,
    required TextStyle style,
    required TextStyle markerStyle,
    required double width,
    required TextScaler scaler,
  }) {
    final fontSize = style.fontSize ?? 24;
    final gap = fontSize * .3;
    final pad = fontSize * .24;
    final sections = <List<List<_Atom>>>[];
    for (final section in content.sections) {
      final atoms = <_Atom>[];
      for (final verse in section.verses) {
        for (final word in verse.words) {
          var w = _measure(word.display, style, scaler) + pad + 1;
          if (word.endsVerse) {
            w +=
                gap +
                _measure('﴿${arabicDigits(verse.ayah)}﴾', markerStyle, scaler) +
                1;
          }
          atoms.add(_Atom(word, word.endsVerse ? verse.ayah : null, w));
        }
      }
      final lines = <List<_Atom>>[];
      var line = <_Atom>[];
      var used = 0.0;
      for (final atom in atoms) {
        final needed = line.isEmpty ? atom.width : used + gap + atom.width;
        if (line.isNotEmpty && needed > width) {
          lines.add(line);
          line = [atom];
          used = atom.width;
        } else {
          line.add(atom);
          used = needed;
        }
      }
      if (line.isNotEmpty) lines.add(line);
      sections.add(lines);
    }
    return _Layout._(
      content: content,
      style: style,
      scaler: scaler,
      width: width,
      gap: gap,
      sections: sections,
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.section, required this.palette});

  final HifzSection section;
  final HifzPalette palette;

  @override
  Widget build(BuildContext context) {
    final gold = palette.gold;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: gold.withValues(alpha: .08),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: gold.withValues(alpha: .45)),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                section.surah.name,
                style: TextStyle(
                  fontFamily: 'Amiri',
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: gold,
                ),
              ),
              const SizedBox(width: 10),
              Text(
                appText(
                  context,
                  'آيَاتُهَا ${arabicDigits(section.surah.ayahs.length)}',
                  '${section.surah.ayahs.length} verses',
                ),
                style: TextStyle(fontSize: 12, color: gold),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
