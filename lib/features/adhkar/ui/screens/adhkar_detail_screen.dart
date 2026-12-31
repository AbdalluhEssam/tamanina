import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/services/service_locator.dart';
import '../../../../core/widgets/tamanina_ui.dart';
import '../../../home/ui/widgets/home_visuals.dart';
import '../../../quran/data/services/mushaf_library.dart';
import '../../data/models/adhkar_model.dart';
import '../cubit/adhkar_cubit.dart';
import '../widgets/adhkar_card.dart';
import 'adhkar_screen.dart';

class AdhkarDetailScreen extends StatefulWidget {
  const AdhkarDetailScreen({super.key, required this.category});

  final AdhkarCategory category;

  @override
  State<AdhkarDetailScreen> createState() => _AdhkarDetailScreenState();
}

class _AdhkarDetailScreenState extends State<AdhkarDetailScreen> {
  late final AdhkarCubit _cubit;
  final _search = TextEditingController();
  bool _favorites = false;

  @override
  void initState() {
    super.initState();
    _cubit = sl<AdhkarCubit>()..loadAdhkar(widget.category);
  }

  @override
  void dispose() {
    _cubit.close();
    _search.dispose();
    super.dispose();
  }

  static bool _matches(AdhkarModel entry, String query) =>
      query.isEmpty ||
      [
        entry.title?.ar,
        entry.title?.en,
        entry.arabicText,
        entry.translation,
      ].nonNulls.any((text) => MushafLibrary.normalize(text).contains(query));

  Widget _searchField(BuildContext context, {required bool found}) => TextField(
    controller: _search,
    onChanged: (_) => setState(() {}),
    textInputAction: TextInputAction.search,
    decoration: InputDecoration(
      prefixIcon: Icon(
        platformIcon(context, Icons.search, CupertinoIcons.search),
      ),
      labelText: appText(context, 'ابحث عن دعاء', 'Search duas'),
      helperText: found ? null : appText(context, 'لا نتائج.', 'No results.'),
    ),
  );

  @override
  Widget build(BuildContext context) => BlocProvider.value(
    value: _cubit,
    child: Scaffold(
      appBar: AppBar(
        title: Text(adhkarCategoryName(context, widget.category)),
        actions: [
          IconButton(
            onPressed: () => setState(() => _favorites = !_favorites),
            tooltip: _favorites
                ? appText(context, 'عرض الكل', 'Show all')
                : appText(context, 'عرض المفضلة', 'Show favorites'),
            icon: Icon(_favorites ? Icons.favorite : Icons.favorite_border),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: ContentFrame(
          child: BlocBuilder<AdhkarCubit, AdhkarState>(
            builder: (context, state) {
              if (state is AdhkarError) {
                return Center(
                  child: OutlinedButton(
                    onPressed: () => _cubit.loadAdhkar(widget.category),
                    child: Text(
                      appText(context, 'إعادة تحميل الأذكار', 'Reload adhkar'),
                    ),
                  ),
                );
              }
              if (state is! AdhkarLoaded) return const ListSkeleton();
              final query = MushafLibrary.normalize(_search.text);
              final entries = [
                for (final entry in state.adhkarList)
                  if ((!_favorites || entry.isFavorite) &&
                      _matches(entry, query))
                    entry,
              ];
              if (entries.isEmpty && query.isEmpty) {
                return Center(
                  child: Text(
                    appText(
                      context,
                      'لا توجد أذكار في المفضلة.',
                      'No favorites in this collection.',
                    ),
                  ),
                );
              }
              return ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: entries.length + 1,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  if (index == 0) {
                    return widget.category.isRoutine
                        ? _Progress(category: widget.category, entries: entries)
                        : _searchField(context, found: entries.isNotEmpty);
                  }
                  final entry = entries[index - 1];
                  return AdhkarCard(
                    key: ValueKey(entry.id),
                    adhkar: entry,
                    collection: widget.category.name,
                    counts: widget.category.isRoutine || entry.count > 1,
                    onFavorite: () => _cubit.toggleFavorite(entry.id),
                    onProgress: () => setState(() {}),
                  );
                },
              );
            },
          ),
        ),
      ),
    ),
  );
}

class _Progress extends StatelessWidget {
  const _Progress({required this.category, required this.entries});

  final AdhkarCategory category;
  final List<AdhkarModel> entries;

  @override
  Widget build(BuildContext context) {
    final colors = HomePalette.of(context);
    final local = MaterialLocalizations.of(context);
    final prefs = sl<SharedPreferences>();
    final completed = entries
        .where(
          (entry) =>
              AdhkarCard.countForToday(prefs, category.name, entry) >=
              entry.count,
        )
        .length;
    final count = local.formatDecimal(completed);
    final total = local.formatDecimal(entries.length);
    return HomePanel(
      background: colors.raised,
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              appText(
                context,
                'أكملت $count من $total اليوم',
                '$count of $total completed today',
              ),
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: completed / entries.length,
              minHeight: 4,
              borderRadius: BorderRadius.circular(3),
              color: colors.accent,
              backgroundColor: colors.border,
            ),
          ],
        ),
      ),
    );
  }
}
