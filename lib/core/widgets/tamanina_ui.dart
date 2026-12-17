import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:skeletonizer/skeletonizer.dart';

String appText(BuildContext context, String arabic, String english) =>
    Localizations.localeOf(context).languageCode == 'ar' ? arabic : english;

IconData platformIcon(BuildContext context, IconData material, IconData ios) =>
    Theme.of(context).platform == TargetPlatform.iOS ? ios : material;

bool usesCupertinoDialogs(BuildContext context) =>
    switch (Theme.of(context).platform) {
      TargetPlatform.iOS || TargetPlatform.macOS => true,
      _ => false,
    };

Future<T?> showAppSheet<T>(BuildContext context, WidgetBuilder builder) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 560),
      builder: (context) => SafeArea(top: false, child: builder(context)),
    );

class AppSheetHeading extends StatelessWidget {
  const AppSheetHeading({
    super.key,
    required this.title,
    this.description,
    this.trailing,
    this.horizontalPadding = 20,
  });

  final String title;
  final String? description;
  final Widget? trailing;
  final double horizontalPadding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(horizontalPadding, 0, horizontalPadding, 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(title, style: theme.textTheme.titleLarge),
                ),
              ),
              ?trailing,
            ],
          ),
          if (description case final description?) ...[
            const SizedBox(height: 5),
            Text(
              description,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// A large action at the top of a sheet.
class AppActionTile extends StatelessWidget {
  const AppActionTile({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Material(
      color: colors.secondaryContainer,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            spacing: 14,
            children: [
              Icon(icon, size: 26, color: colors.onSecondaryContainer),
              Text(
                label,
                style: theme.textTheme.titleSmall?.copyWith(
                  color: colors.onSecondaryContainer,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Related [AppActionRow]s in one outlined card.
class AppActionGroup extends StatelessWidget {
  const AppActionGroup({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surfaceContainerLowest,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: colors.outlineVariant),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (index, child) in children.indexed) ...[
            if (index > 0)
              Divider(height: 1, indent: 54, color: colors.outlineVariant),
            child,
          ],
        ],
      ),
    );
  }
}

class AppActionRow extends StatelessWidget {
  const AppActionRow({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.opensScreen = true,
  });

  final IconData icon;
  final String label;

  /// Null shows the row as unavailable.
  final VoidCallback? onTap;

  /// Whether tapping leads somewhere else, which a chevron announces.
  final bool opensScreen;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ListTile(
      minTileHeight: 52,
      contentPadding: const EdgeInsetsDirectional.fromSTEB(16, 0, 12, 0),
      horizontalTitleGap: 14,
      leading: Icon(icon),
      iconColor: colors.secondary,
      title: Text(label),
      trailing: opensScreen
          ? Icon(appChevron(context), color: colors.onSurfaceVariant)
          : null,
      enabled: onTap != null,
      onTap: onTap,
    );
  }
}

class AppPaperDialog extends StatelessWidget {
  const AppPaperDialog({
    super.key,
    required this.icon,
    required this.title,
    required this.content,
    required this.action,
    required this.onAction,
    this.cancel,
    this.onCancel,
    this.destructive = false,
  });

  final IconData icon;
  final String title;
  final Widget content;
  final String action;
  final VoidCallback onAction;
  final String? cancel;
  final VoidCallback? onCancel;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
      constraints: const BoxConstraints(maxWidth: 390),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(22, 22, 22, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: destructive
                      ? colors.errorContainer
                      : colors.secondaryContainer,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: SizedBox.square(
                  dimension: 48,
                  child: Icon(
                    icon,
                    color: destructive
                        ? colors.onErrorContainer
                        : colors.onSecondaryContainer,
                    size: 25,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Semantics(
              header: true,
              child: Text(title, style: theme.textTheme.titleLarge),
            ),
            const SizedBox(height: 8),
            DefaultTextStyle(
              style: (theme.textTheme.bodyMedium ?? const TextStyle()).copyWith(
                color: colors.onSurfaceVariant,
              ),
              child: content,
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: onAction,
              style: destructive
                  ? FilledButton.styleFrom(
                      backgroundColor: colors.error,
                      foregroundColor: colors.onError,
                    )
                  : null,
              child: Text(action, textAlign: TextAlign.center),
            ),
            if (cancel case final label?)
              TextButton(
                onPressed: onCancel ?? () => Navigator.pop(context),
                child: Text(label, textAlign: TextAlign.center),
              )
            else
              const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

/// An in-app explanation or confirmation, presented with the platform's route.
Future<bool?> showAppPrompt(
  BuildContext context, {
  required IconData icon,
  required String title,
  required String body,
  required String action,
  String? cancel,
  bool dismissible = true,
  bool destructive = false,
}) => _showPaperDialog<bool>(
  context,
  barrierDismissible: dismissible,
  builder: (dialogContext) => AppPaperDialog(
    icon: icon,
    title: title,
    content: Text(body),
    action: action,
    onAction: () => Navigator.pop(dialogContext, true),
    cancel: cancel,
    onCancel: () => Navigator.pop(dialogContext, false),
    destructive: destructive,
  ),
);

Future<T?> _showPaperDialog<T>(
  BuildContext context, {
  bool? barrierDismissible,
  required WidgetBuilder builder,
}) {
  // Cupertino dialog routes do not capture the caller's reading theme.
  final theme = Theme.of(context);
  return showAdaptiveDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    builder: (_) => Theme(
      data: theme,
      child: Builder(builder: builder),
    ),
  );
}

Future<int?> showQuranPageDialog(
  BuildContext context, {
  required int current,
  required int pageCount,
}) {
  var target = current;
  int parse(String text) {
    final digits = text.trim().replaceAllMapped(RegExp('[٠-٩۰-۹]'), (match) {
      final code = match[0]!.codeUnitAt(0);
      return '${code >= 0x06f0 ? code - 0x06f0 : code - 0x0660}';
    });
    return (int.tryParse(digits) ?? current).clamp(1, pageCount);
  }

  final range = '1–$pageCount';
  return _showPaperDialog<int>(
    context,
    builder: (context) {
      void submit(String value) => Navigator.pop(context, parse(value));
      final ios = usesCupertinoDialogs(context);
      return AppPaperDialog(
        icon: platformIcon(
          context,
          Icons.menu_book_outlined,
          CupertinoIcons.book,
        ),
        title: appText(context, 'انتقل إلى صفحة', 'Go to page'),
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (ios)
              CupertinoTextFormFieldRow(
                initialValue: '$current',
                padding: const EdgeInsets.symmetric(vertical: 5),
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.go,
                onChanged: (value) => target = parse(value),
                onFieldSubmitted: submit,
              )
            else
              TextFormField(
                initialValue: '$current',
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.go,
                onChanged: (value) => target = parse(value),
                onFieldSubmitted: submit,
              ),
            const SizedBox(height: 5),
            Text(range, textDirection: TextDirection.ltr),
          ],
        ),
        action: appText(context, 'انتقل', 'Go'),
        onAction: () => Navigator.pop(context, target),
        cancel: appText(context, 'إلغاء', 'Cancel'),
      );
    },
  );
}

IconData appChevron(BuildContext context, {bool backwards = false}) {
  if (Theme.of(context).platform == TargetPlatform.iOS) {
    final pointsLeft =
        (Directionality.of(context) == TextDirection.rtl) != backwards;
    return pointsLeft
        ? CupertinoIcons.chevron_left
        : CupertinoIcons.chevron_right;
  }
  // Material chevron_*_rounded sets matchTextDirection: true, so Icon mirrors
  // chevron_right_rounded into a left-pointing chevron in RTL automatically.
  return backwards ? Icons.chevron_left_rounded : Icons.chevron_right_rounded;
}

class ContentFrame extends StatelessWidget {
  const ContentFrame({super.key, required this.child, this.maxWidth = 760});

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: child,
    ),
  );
}

class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 48});

  final double size;

  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/images/brand_mark.png',
    width: size,
    height: size,
    excludeFromSemantics: true,
  );
}

class AppSkeleton extends StatelessWidget {
  const AppSkeleton({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    label: appText(context, 'جارٍ التحميل', 'Loading'),
    liveRegion: true,
    child: ExcludeSemantics(
      child: TickerMode(
        enabled: !MediaQuery.disableAnimationsOf(context),
        child: SkeletonizerConfig(
          data: SkeletonizerConfigData(
            brightness: Theme.of(context).brightness,
          ),
          child: Skeletonizer(child: child),
        ),
      ),
    ),
  );
}

class ListSkeleton extends StatelessWidget {
  const ListSkeleton({super.key, this.rows = 5});

  final int rows;

  @override
  Widget build(BuildContext context) => ContentFrame(
    child: AppSkeleton(
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: rows,
        itemBuilder: (_, index) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Card(
            child: ListTile(
              leading: const CircleAvatar(),
              title: Text(BoneMock.words(2 + index % 3)),
              subtitle: Text(BoneMock.words(4)),
            ),
          ),
        ),
      ),
    ),
  );
}
