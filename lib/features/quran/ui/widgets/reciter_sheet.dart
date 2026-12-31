// Hallmark · component: reciter picker · existing Tamanina visual system
import 'package:flutter/material.dart';

import '../../../../core/audio/audio_catalog.dart';
import '../../../../core/audio/audio_library.dart';
import '../../../../core/widgets/tamanina_ui.dart';

/// Lets the reader choose whose recitation to hear, and remembers it. Returns
/// null when the choice did not change.
Future<Reciter?> showReciterSheet(BuildContext context) async {
  final catalog = await loadAudioCatalog(network: false);
  final selected = catalog.reciter(await savedReciterId());
  if (!context.mounted) return null;
  final chosen = await showAppSheet<Reciter>(
    context,
    (_) => _ReciterSheet(reciters: catalog.reciters, selected: selected),
  );
  if (chosen == null || chosen.id == selected.id) return null;
  await saveReciterId(chosen.id);
  return chosen;
}

class _ReciterSheet extends StatefulWidget {
  const _ReciterSheet({required this.reciters, required this.selected});

  final List<Reciter> reciters;
  final Reciter selected;

  @override
  State<_ReciterSheet> createState() => _ReciterSheetState();
}

class _ReciterSheetState extends State<_ReciterSheet> {
  static const _rowHeight = 56.0;

  late final _scroll = ScrollController(
    // Opens with the current reciter in view.
    initialScrollOffset:
        (widget.reciters.indexWhere((r) => r.id == widget.selected.id) - 2)
            .clamp(0, widget.reciters.length) *
        _rowHeight,
  );

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * .72,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppSheetHeading(
            title: appText(context, 'اختر القارئ', 'Choose the reciter'),
            description: appText(
              context,
              'يُحفظ اختيارك لكل تلاواتك في المصحف.',
              'Your choice is kept for every recitation in the Mushaf.',
            ),
          ),
          Flexible(
            child: ListView.builder(
              controller: _scroll,
              shrinkWrap: true,
              padding: const EdgeInsets.only(bottom: 12),
              itemExtent: _rowHeight,
              itemCount: widget.reciters.length,
              itemBuilder: (context, index) {
                final reciter = widget.reciters[index];
                final selected = reciter.id == widget.selected.id;
                return ListTile(
                  selected: selected,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                  title: Text(
                    appText(context, reciter.nameAr, reciter.nameEn),
                    style: selected
                        ? const TextStyle(fontWeight: FontWeight.w700)
                        : null,
                  ),
                  trailing: selected
                      ? Icon(Icons.check_rounded, color: colors.secondary)
                      : null,
                  onTap: () => Navigator.pop(context, reciter),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
