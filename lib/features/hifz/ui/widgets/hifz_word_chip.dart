import 'package:flutter/material.dart';

import '../../../../core/widgets/quran_text.dart';
import '../../../../core/widgets/tamanina_ui.dart';
import '../../data/hifz_lexicon.dart';
import 'hifz_style.dart';

/// How a word looks on the test page.
enum HifzLook {
  /// Not said yet: only a faint veil shows where the word is.
  veiled,

  /// The word to say next.
  next,

  /// The next word with its first letter given away.
  hinted,

  /// Said correctly.
  revealed,

  /// Said wrongly or skipped.
  wrong,

  /// Its recording is playing, so it is shown whatever its state.
  playing,
}

/// One word of the page. A veiled word keeps its width, so the lines do not
/// move when words appear.
class HifzWordChip extends StatefulWidget {
  const HifzWordChip({
    super.key,
    required this.word,
    required this.look,
    required this.palette,
    required this.style,
    required this.onTap,
    this.pulse,
  });

  final HifzWord word;
  final HifzLook look;
  final HifzPalette palette;

  /// The text style of the page; its color is replaced.
  final TextStyle style;
  final VoidCallback onTap;

  /// Drives the glow around the next word while listening.
  final Animation<double>? pulse;

  @override
  State<HifzWordChip> createState() => _HifzWordChipState();
}

class _HifzWordChipState extends State<HifzWordChip>
    with SingleTickerProviderStateMixin {
  late final AnimationController _flash = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  @override
  void didUpdateWidget(HifzWordChip old) {
    super.didUpdateWidget(old);
    final appeared =
        widget.look == HifzLook.revealed &&
        (old.look == HifzLook.veiled ||
            old.look == HifzLook.next ||
            old.look == HifzLook.hinted);
    if (appeared && !MediaQuery.disableAnimationsOf(context)) {
      _flash.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _flash.dispose();
    super.dispose();
  }

  static final _firstLetter = RegExp(r'^[ء-يٱ][ً-ٰٟۖ-ۭ]*');

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final look = widget.look;
    final shown =
        look == HifzLook.revealed ||
        look == HifzLook.wrong ||
        look == HifzLook.playing;
    final fontSize = widget.style.fontSize ?? 24;

    final textColor = switch (look) {
      HifzLook.wrong => p.error,
      HifzLook.playing => p.gold,
      HifzLook.revealed => p.ink,
      _ => Colors.transparent,
    };
    final base = widget.style.copyWith(
      // The chip is as tall as one line; the page style sets the spacing.
      height: 1.0,
      color: textColor,
      decoration: look == HifzLook.wrong
          ? TextDecoration.underline
          : TextDecoration.none,
      decorationStyle: TextDecorationStyle.wavy,
      decorationColor: p.error,
      decorationThickness: 1.2,
    );

    Widget text = AnimatedDefaultTextStyle(
      style: base,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOut,
      child: look == HifzLook.hinted
          ? Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text:
                        _firstLetter
                            .firstMatch(widget.word.display)
                            ?.group(0) ??
                        '',
                    style: TextStyle(color: p.gold),
                  ),
                  quranSpan(widget.word.display.replaceFirst(_firstLetter, '')),
                ],
              ),
              textDirection: TextDirection.rtl,
            )
          : Text.rich(
              quranSpan(widget.word.display),
              textDirection: TextDirection.rtl,
            ),
    );

    final veilColor = switch (look) {
      HifzLook.veiled => p.veil,
      HifzLook.next || HifzLook.hinted => p.gold.withValues(alpha: .16),
      HifzLook.wrong => p.error.withValues(alpha: .12),
      HifzLook.playing => p.gold.withValues(alpha: .14),
      HifzLook.revealed => Colors.transparent,
    };

    final pill = AnimatedBuilder(
      animation: Listenable.merge([_flash, ?widget.pulse]),
      builder: (context, child) {
        // Gold wash that fades as a word turns to ink.
        final wash =
            (1 - Curves.easeOut.transform(_flash.value)) *
            (_flash.isAnimating ? .38 : 0);
        final glow = look == HifzLook.next && widget.pulse != null
            ? widget.pulse!.value
            : look == HifzLook.hinted
            ? 1.0
            : 0.0;
        return DecoratedBox(
          decoration: BoxDecoration(
            color: Color.alphaBlend(p.gold.withValues(alpha: wash), veilColor),
            borderRadius: BorderRadius.circular(fontSize * .22),
            border: look == HifzLook.next || look == HifzLook.hinted
                ? Border.all(
                    color: p.gold.withValues(alpha: .35 + .5 * glow),
                    width: 1.2,
                  )
                : null,
          ),
          child: child,
        );
      },
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: fontSize * .12,
          vertical: fontSize * .06,
        ),
        child: text,
      ),
    );

    final lineGap = ((widget.style.height ?? 1.6) - 1) / 2 * fontSize;
    return Semantics(
      button: true,
      label: shown
          ? widget.word.display
          : appText(context, 'كلمة مخفية', 'Hidden word'),
      excludeSemantics: !shown,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: lineGap.clamp(0, 40)),
          child: pill,
        ),
      ),
    );
  }
}
