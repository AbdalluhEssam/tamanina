import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../features/statistics/data/streak.dart';
import '../../features/statistics/data/worship_activity.dart';
import '../settings/settings_repository.dart';
import 'location_service.dart';
import 'prayer_service_enhanced.dart';
import 'service_locator.dart';

/// The widgets offered in the app. Earlier ones that only opened a screen are
/// still served where they were placed.
enum HomeWidgetKind { prayer, streak, dhikr, tasbeeh }

class HomeWidgetsService {
  HomeWidgetsService(this._prayers);

  static const _channel = MethodChannel('com.abdalluh.tamanina/home_widgets');
  final PrayerServiceEnhanced _prayers;
  int _revision = 0;
  String? _previous;
  Timer? _tasbeehUpdate;
  Timer? _streakUpdate;
  StreamSubscription<BoxEvent>? _worship;

  /// Whether the prayer times stay in the notification shade (Android).
  static const prayerBoardKey = 'prayer_board';

  bool get _supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  /// Keeps the streak widgets in step with the worship log.
  void followStreak() {
    if (!_supported || !WorshipLog.isAvailable || _worship != null) return;
    _worship = WorshipLog.box.watch().listen((_) {
      _streakUpdate?.cancel();
      _streakUpdate = Timer(const Duration(milliseconds: 500), _publishStreak);
    });
    unawaited(_publishStreak());
  }

  Future<void> _publishStreak() async {
    final streak = Streak.read();
    String key(DateTime date) => date.toIso8601String().split('T').first;
    // Enough days for a week row that starts on any weekday.
    final recent = [
      for (var back = 0; back < 7; back++)
        DateTime(
          streak.today.year,
          streak.today.month,
          streak.today.day - back,
        ),
    ];
    try {
      await _channel.invokeMethod<void>(
        'publishStreak',
        jsonEncode({
          'length': streak.length,
          'aliveUntil': key(streak.aliveUntil),
          'days': [
            for (final day in recent)
              if (streak.stateOf(day) == StreakDay.done) key(day),
          ],
          'excused': [
            for (final day in recent)
              if (streak.stateOf(day) == StreakDay.excused) key(day),
          ],
        }),
      );
    } catch (error) {
      debugPrint('Streak widget unavailable: ${error.runtimeType}');
    }
  }

  /// Shows or hides the prayer times notification, as the user chose.
  Future<void> updatePrayerBoard() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    final prefs = await SharedPreferences.getInstance();
    final allowed =
        !sl.isRegistered<SettingsRepository>() ||
        sl<SettingsRepository>().currentSettings.notificationsEnabled;
    try {
      await _channel.invokeMethod<void>(
        'prayerBoard',
        allowed && (prefs.getBool(prayerBoardKey) ?? true),
      );
    } catch (error) {
      debugPrint('Prayer board unavailable: ${error.runtimeType}');
    }
  }

  void publishTasbeeh(int count) {
    if (!_supported) return;
    _tasbeehUpdate?.cancel();
    _tasbeehUpdate = Timer(const Duration(milliseconds: 300), () async {
      try {
        await _channel.invokeMethod<void>('publishTasbeeh', count);
      } catch (error) {
        debugPrint('Tasbeeh widget unavailable: ${error.runtimeType}');
      }
    });
  }

  Future<bool> requestAndroidPin(HomeWidgetKind kind) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
    try {
      return await _channel.invokeMethod<bool>('pin', kind.name) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> refresh(String languageCode) async {
    if (!_supported) return;
    followStreak();
    final revision = ++_revision;
    final arabic = languageCode == 'ar';
    final zone = _prayers.locationTimeZone;
    final now = tz.TZDateTime.now(zone);
    final entries = <Map<String, Object>>[];
    Map<String, Object> entry(PrayerTimeData prayer) => {
      'name': arabic ? prayer.nameArabic : prayer.name,
      'at': prayer.time.millisecondsSinceEpoch,
    };
    var city = '';
    PrayerTimeData? previous;
    try {
      // Until Fajr the current prayer is last night's Isha.
      previous = (await _prayers.getPrayerTimes(
        tz.TZDateTime(zone, now.year, now.month, now.day - 1),
      ))?.isha;
      for (var day = 0; day < 35; day++) {
        final date = tz.TZDateTime(zone, now.year, now.month, now.day + day);
        final times = await _prayers.getPrayerTimes(date);
        if (revision != _revision) return;
        if (times == null) break;
        city = localizedCityName(times.cityName, arabic: arabic);
        entries.addAll(times.obligatoryPrayers.map(entry));
      }
    } catch (_) {
      // Keep the last published schedule if calculation fails.
      return;
    }
    if (revision != _revision) return;
    final payload = jsonEncode({
      'language': arabic ? 'ar' : 'en',
      'zone': zone.name,
      'city': city,
      'prayers': entries,
      if (previous != null) 'previous': entry(previous),
    });
    if (_previous != payload) {
      try {
        await _channel.invokeMethod<void>('publish', payload);
        if (revision == _revision) _previous = payload;
      } catch (error) {
        debugPrint('Home-screen widgets unavailable: ${error.runtimeType}');
      }
    }
    await updatePrayerBoard();
  }
}
