import 'package:flutter/material.dart';

import '../../features/home/ui/widgets/home_visuals.dart';

/// The heading above a panel on a worship screen.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key, this.trailing});

  final String title;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    final colors = HomePalette.of(context);
    final type = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                title,
                style: type.titleMedium?.copyWith(
                  color: colors.ink,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          if (trailing case final trailing?)
            Text(
              trailing,
              style: type.labelLarge?.copyWith(color: colors.accent),
            ),
        ],
      ),
    );
  }
}
