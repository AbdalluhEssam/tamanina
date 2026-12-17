import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/audio/audio_catalog.dart';
import '../../../../core/audio/audio_library.dart';
import '../../../../core/audio/download_center.dart';
import '../../../../core/widgets/tamanina_ui.dart';
import '../../../chatbot/data/services/local_assistant_model.dart';
import '../../../quran/data/services/mushaf_pages.dart';

/// Lets the user choose and download the optional packs. Shown once after the
/// first launch and available later from Settings.
Future<void> showPacksSheet(BuildContext context, {bool firstRun = false}) {
  if (firstRun) unawaited(DownloadCenter.markOffered());
  return showAppSheet<void>(context, (_) => _PacksSheet(firstRun: firstRun));
}

class _PackRow {
  const _PackRow({
    required this.id,
    required this.titleAr,
    required this.titleEn,
    required this.detailAr,
    required this.detailEn,
    required this.bytes,
    required this.installed,
    required this.recommended,
  });

  final String id;
  final String titleAr;
  final String titleEn;
  final String detailAr;
  final String detailEn;
  final int bytes;
  final bool installed;
  final bool recommended;
}

class _PacksSheet extends StatefulWidget {
  const _PacksSheet({required this.firstRun});

  final bool firstRun;

  @override
  State<_PacksSheet> createState() => _PacksSheetState();
}

class _PacksSheetState extends State<_PacksSheet> {
  late Future<List<_PackRow>> _rows = _load();
  var _wasBusy = false;
  final _selected = <String>{};
  var _initialized = false;
  late AudioCatalog _catalog;

  Future<List<_PackRow>> _load() async {
    _catalog = await loadAudioCatalog();
    final library = await AudioLibrary.open();
    await MushafPages.instance.init();
    await LocalAssistantModel.instance.check();
    final rows = <_PackRow>[];
    final mushaf = _catalog.mushaf;
    if (mushaf != null) {
      rows.add(
        _PackRow(
          id: DownloadCenter.mushafId,
          titleAr: 'صفحات المصحف',
          titleEn: 'Mushaf pages',
          detailAr: 'القراءة بالصفحات المطبوعة بدون إنترنت',
          detailEn: 'Read the printed pages offline',
          bytes: MushafPages.instance.remainingBytes(mushaf),
          installed: MushafPages.instance.remainingBytes(mushaf) == 0,
          recommended: true,
        ),
      );
    }
    for (final voice in _catalog.adhanVoices.where((v) => !v.isBundled)) {
      rows.add(
        _PackRow(
          id: DownloadCenter.adhanId(voice.id),
          titleAr: 'أذان ${voice.nameAr}',
          titleEn: 'Adhan by ${voice.nameEn}',
          detailAr: voice.credit ?? 'صوت مؤذن إضافي',
          detailEn: voice.credit ?? 'Additional muezzin voice',
          bytes: library.downloadBytes(voice),
          installed: await library.isAdhanInstalled(voice),
          recommended: false,
        ),
      );
    }
    final model = LocalAssistantModel.instance;
    if (model.supported) {
      rows.add(
        _PackRow(
          id: DownloadCenter.assistantId,
          titleAr: 'المساعد على الجهاز',
          titleEn: 'On-device assistant',
          detailAr:
              'اختياري. المساعد يعمل أونلاين في الأثناء، وهذا يتيح الإجابة بدون إنترنت.',
          detailEn:
              'Optional. The assistant works online meanwhile; this lets it answer offline.',
          bytes: LocalAssistantModel.expectedBytes,
          installed: model.status == LocalModelStatus.ready,
          recommended: false,
        ),
      );
    }
    return rows;
  }

  @override
  void initState() {
    super.initState();
    DownloadCenter.instance.addListener(_onDownloads);
  }

  @override
  void dispose() {
    DownloadCenter.instance.removeListener(_onDownloads);
    super.dispose();
  }

  /// Re-reads what is installed once a batch of downloads finishes.
  void _onDownloads() {
    final busy = DownloadCenter.instance.busy;
    if (_wasBusy && !busy && mounted) {
      setState(() {
        _rows = _load();
      });
    }
    _wasBusy = busy;
  }

  String _size(BuildContext context, int bytes) {
    final megabytes = bytes >= 1 << 20;
    final number = megabytes ? bytes / (1 << 20) : (bytes / 1024).ceil();
    final format = NumberFormat.decimalPattern(
      Localizations.localeOf(context).toString(),
    )..maximumFractionDigits = megabytes && number < 100 ? 1 : 0;
    final value = format.format(number);
    return megabytes
        ? appText(context, '$value م.ب', '$value MB')
        : appText(context, '$value ك.ب', '$value KB');
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.85,
        ),
        child: FutureBuilder<List<_PackRow>>(
          future: _rows,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      appText(
                        context,
                        'تعذّر عرض التحميلات',
                        'Could not load downloads',
                      ),
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: () => setState(() => _rows = _load()),
                      child: Text(appText(context, 'حاول مجددًا', 'Try again')),
                    ),
                  ],
                ),
              );
            }
            final rows = snapshot.data;
            if (rows == null) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppSheetHeading(
                    title: appText(context, 'التحميلات', 'Downloads'),
                  ),
                  const SizedBox(height: 160, child: ListSkeleton(rows: 3)),
                ],
              );
            }
            if (!_initialized) {
              _initialized = true;
              _selected.addAll(
                rows
                    .where((r) => r.recommended && !r.installed)
                    .map((r) => r.id),
              );
            }
            return ListenableBuilder(
              listenable: DownloadCenter.instance,
              builder: (context, _) => _content(context, rows),
            );
          },
        ),
      ),
    );
  }

  Widget _content(BuildContext context, List<_PackRow> rows) {
    final center = DownloadCenter.instance;
    final pending = rows.where((r) => _selected.contains(r.id) && !r.installed);
    final total = pending.fold<int>(0, (sum, r) => sum + r.bytes);
    final colors = Theme.of(context).colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AppSheetHeading(
          title: appText(context, 'التحميلات', 'Downloads'),
          description: appText(
            context,
            'اختر ما تريد حفظه على جهازك للاستخدام بدون إنترنت.',
            'Choose what to keep on your device for offline use.',
          ),
        ),
        Divider(height: 1, color: colors.outlineVariant),
        Flexible(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(12, 5, 12, 5),
            shrinkWrap: true,
            itemCount: rows.length,
            separatorBuilder: (_, _) => Divider(
              height: 1,
              indent: 12,
              endIndent: 12,
              color: colors.outlineVariant,
            ),
            itemBuilder: (context, index) => _row(context, rows[index], center),
          ),
        ),
        Divider(height: 1, color: colors.outlineVariant),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(
                    appText(
                      context,
                      widget.firstRun ? 'لاحقًا' : 'إغلاق',
                      widget.firstRun ? 'Later' : 'Close',
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: pending.isEmpty || center.busy
                      ? null
                      : () => unawaited(
                          center.start(pending.map((r) => r.id), _catalog),
                        ),
                  child: Text(
                    center.busy
                        ? appText(context, 'التحميل جارٍ', 'Downloading…')
                        : pending.isEmpty
                        ? appText(context, 'لا شيء للتحميل', 'Nothing selected')
                        : appText(
                            context,
                            'حمّل (${_size(context, total)})',
                            'Download (${_size(context, total)})',
                          ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _row(BuildContext context, _PackRow row, DownloadCenter center) {
    final running = center.isRunning(row.id);
    final progress = center.progress(row.id);
    final failed = center.hasFailed(row.id);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return CheckboxListTile(
      controlAffinity: ListTileControlAffinity.trailing,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      value: row.installed || _selected.contains(row.id),
      onChanged: row.installed || running
          ? null
          : (value) => setState(() {
              if (value == true) {
                _selected.add(row.id);
              } else {
                _selected.remove(row.id);
              }
            }),
      title: Text(
        appText(context, row.titleAr, row.titleEn),
        style: theme.textTheme.titleSmall,
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(appText(context, row.detailAr, row.detailEn)),
          const SizedBox(height: 3),
          Text(
            row.installed
                ? appText(context, 'محفوظ على الجهاز', 'Saved on this device')
                : _size(context, row.bytes),
            style: theme.textTheme.labelMedium?.copyWith(
              color: colors.secondary,
            ),
          ),
          if (running)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                children: [
                  Expanded(
                    child: LinearProgressIndicator(
                      value: (progress ?? 0) > 0 ? progress : null,
                      minHeight: 4,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  if ((progress ?? 0) > 0)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(start: 8),
                      child: Text(
                        '${((progress ?? 0) * 100).round()}%',
                        style: theme.textTheme.labelSmall,
                      ),
                    ),
                  IconButton(
                    tooltip: appText(context, 'إلغاء', 'Cancel'),
                    icon: const Icon(Icons.close),
                    onPressed: () => center.cancel(row.id),
                  ),
                ],
              ),
            ),
          if (failed)
            Text(
              appText(
                context,
                'تعذّر التحميل. تحقق من الاتصال وحاول مرة أخرى.',
                'Download failed. Check your connection and try again.',
              ),
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
        ],
      ),
    );
  }
}
