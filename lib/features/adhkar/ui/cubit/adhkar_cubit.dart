import 'dart:convert';

import 'package:equatable/equatable.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/content/hadith_library.dart';
import '../../data/models/adhkar_model.dart';

part 'adhkar_state.dart';

/// The collections of adhkar. Their order is not stored, but their names are:
/// favourites and the day's counts are kept under them.
enum AdhkarCategory {
  morning('morning'),
  evening('evening'),
  sleep('sleep'),
  postPrayer('post_prayer'),
  misc('misc'),
  situations('situations'),
  prayer('prayer'),
  quran('quran');

  const AdhkarCategory(this._file);

  final String _file;

  String get asset => 'assets/data/adhkar/${_file}_adhkar.json';

  /// Whether the collection is said as a whole each day, so that its progress
  /// is worth showing. The others are looked through for the dua one needs.
  bool get isRoutine => index <= misc.index;
}

class AdhkarCubit extends Cubit<AdhkarState> {
  AdhkarCubit(this._prefs) : super(AdhkarInitial());

  final SharedPreferences _prefs;

  Future<void> loadAdhkar(AdhkarCategory category) async {
    try {
      emit(AdhkarLoading());
      final (source, _) = await (
        rootBundle.loadString(category.asset),
        // The cards show where each dhikr was narrated.
        HadithLibrary.load(),
      ).wait;
      final favorites = _loadFavorites(category);
      final adhkarList = [
        for (final json in jsonDecode(source) as List)
          AdhkarModel.fromJson(json as Map<String, dynamic>),
      ].map((entry) => entry.withFavorite(favorites.contains(entry.id)));

      if (isClosed) return;
      emit(AdhkarLoaded(adhkarList: adhkarList.toList(), category: category));
    } catch (e) {
      if (isClosed) return;
      emit(AdhkarError(message: 'فشل تحميل الأذكار: $e'));
    }
  }

  Future<void> toggleFavorite(int adhkarId) async {
    final currentState = state;
    if (currentState is! AdhkarLoaded) return;

    try {
      final favorites = _loadFavorites(currentState.category);
      final isFavorite = favorites.add(adhkarId);
      if (!isFavorite) favorites.remove(adhkarId);
      await _saveFavorites(currentState.category, favorites);

      if (isClosed) return;
      emit(
        AdhkarLoaded(
          adhkarList: [
            for (final entry in currentState.adhkarList)
              entry.id == adhkarId ? entry.withFavorite(isFavorite) : entry,
          ],
          category: currentState.category,
        ),
      );
    } catch (e) {
      if (isClosed) return;
      emit(AdhkarError(message: 'فشل تحديث المفضلة: $e'));
    }
  }

  Set<int> _loadFavorites(AdhkarCategory category) {
    final stored =
        _prefs.getStringList('favorite_adhkar_${category.name}') ??
        // Releases before the collections were separated kept one list.
        (category.isRoutine ? _prefs.getStringList('favorite_adhkar') : null);
    return {...?stored?.map(int.tryParse).whereType<int>()};
  }

  Future<void> _saveFavorites(AdhkarCategory category, Set<int> favorites) =>
      _prefs.setStringList('favorite_adhkar_${category.name}', [
        for (final id in favorites) '$id',
      ]);
}
