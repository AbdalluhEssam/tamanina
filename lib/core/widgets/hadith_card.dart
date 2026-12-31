// Hallmark · component: hadith quotation · existing Tamanina visual system
import 'package:flutter/material.dart';

import '../../features/home/ui/widgets/home_visuals.dart';
import '../content/hadith_library.dart';
import 'tamanina_ui.dart';

/// A bundled narration with its source and grading.
class HadithCard extends StatefulWidget {
  const HadithCard(
    this.id, {
    super.key,
    this.label,
    this.brief = false,
    this.onDark = false,
  });

  /// A HadeethEnc id from [HadithLibrary].
  final String id;

  /// A short heading above the narration.
  final String? label;

  /// Shows the source's one-line title instead of the whole narration.
  final bool brief;

  /// For cards on the app's dark green artwork in either theme.
  final bool onDark;

  @override
  State<HadithCard> createState() => _HadithCardState();
}

class _HadithCardState extends State<HadithCard> {
  final _library = HadithLibrary.load();

  @override
  Widget build(BuildContext context) => FutureBuilder(
    initialData: HadithLibrary.loaded,
    future: _library,
    builder: (context, snapshot) {
      final hadith = snapshot.data?[widget.id];
      // Loading a small bundled file is quicker than a visible placeholder.
      return hadith == null
          ? const SizedBox(width: double.infinity)
          : _card(context, hadith);
    },
  );

  Widget _card(BuildContext context, Hadith hadith) {
    final type = Theme.of(context).textTheme;
    final colors = HomePalette.of(context);
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    final inArabic = hadith.showsArabic(arabic: arabic);
    final ink = widget.onDark ? HomePalette.ivory : colors.ink;
    final muted = widget.onDark ? HomePalette.mist : colors.muted;
    final accent = widget.onDark ? HomePalette.gold : colors.accent;
    return Semantics(
      container: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: widget.onDark
              ? HomePalette.night.withValues(alpha: .46)
              : colors.raised,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (widget.label case final label?) ...[
                Text(
                  label,
                  style: type.labelLarge?.copyWith(
                    color: accent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
              ],
              Text(
                widget.brief
                    ? hadith.title(arabic: arabic)
                    : hadith.text(arabic: arabic),
                textDirection: inArabic ? TextDirection.rtl : TextDirection.ltr,
                style: inArabic
                    ? type.titleMedium?.copyWith(
                        color: ink,
                        fontFamily: 'Amiri',
                        fontSize: 19,
                        height: 1.75,
                        fontWeight: FontWeight.w400,
                      )
                    : type.bodyLarge?.copyWith(color: ink, height: 1.5),
              ),
              const SizedBox(height: 8),
              Text(
                [
                  hadith.reference(arabic: arabic),
                  if (hadith.origin == null)
                    '${appText(context, 'المصدر', 'Source')}: '
                        '${HadithLibrary.credit}',
                ].join('\n'),
                style: type.bodySmall?.copyWith(color: muted, height: 1.5),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
