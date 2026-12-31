import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// How a page went the last times it was recited from memory.
@immutable
class HifzPageRecord {
  const HifzPageRecord({
    required this.best,
    required this.last,
    required this.attempts,
    required this.at,
  });

  /// Share of words recited correctly the first time, 0..1.
  final double best;
  final double last;
  final int attempts;
  final DateTime at;

  Map<String, Object> toJson() => {
    'best': best,
    'last': last,
    'attempts': attempts,
    'at': at.toIso8601String(),
  };

  static HifzPageRecord? fromJson(Object? json) {
    if (json is! Map) return null;
    final at = DateTime.tryParse('${json['at']}');
    final best = json['best'], last = json['last'], attempts = json['attempts'];
    if (at == null || best is! num || last is! num || attempts is! int) {
      return null;
    }
    return HifzPageRecord(
      best: best.toDouble().clamp(0, 1),
      last: last.toDouble().clamp(0, 1),
      attempts: attempts,
      at: at,
    );
  }
}

/// Settings and results of the recitation checker, kept on the device.
class HifzStore {
  HifzStore(this._preferences);

  final SharedPreferences _preferences;

  static const _recordsKey = 'hifz_records_v1';
  static const _strictKey = 'hifz_strict';
  static const _showHeardKey = 'hifz_show_heard';
  static const _correctAloudKey = 'hifz_correct_aloud';
  static const _consentKey = 'hifz_mic_explained';
  static const _lastPageKey = 'hifz_last_page';

  static Future<HifzStore> open() async =>
      HifzStore(await SharedPreferences.getInstance());

  bool get strict => _preferences.getBool(_strictKey) ?? false;
  Future<void> setStrict(bool value) => _preferences.setBool(_strictKey, value);

  bool get showHeard => _preferences.getBool(_showHeardKey) ?? false;
  Future<void> setShowHeard(bool value) =>
      _preferences.setBool(_showHeardKey, value);

  /// Whether a wrong word is recited correctly as soon as it is noticed.
  bool get correctAloud => _preferences.getBool(_correctAloudKey) ?? false;
  Future<void> setCorrectAloud(bool value) =>
      _preferences.setBool(_correctAloudKey, value);

  /// Whether the explanation of what the microphone is used for was accepted.
  bool get explained => _preferences.getBool(_consentKey) ?? false;
  Future<void> setExplained() => _preferences.setBool(_consentKey, true);

  int? get lastPage => _preferences.getInt(_lastPageKey);
  Future<void> setLastPage(int page) => _preferences.setInt(_lastPageKey, page);

  Map<int, HifzPageRecord> records() {
    final text = _preferences.getString(_recordsKey);
    if (text == null) return {};
    try {
      final decoded = jsonDecode(text) as Map<String, dynamic>;
      return {
        for (final entry in decoded.entries)
          ?int.tryParse(entry.key): ?HifzPageRecord.fromJson(entry.value),
      };
    } catch (_) {
      return {};
    }
  }

  HifzPageRecord? record(int page) => records()[page];

  /// Adds a finished attempt at [page] with [score] (0..1).
  Future<HifzPageRecord> save(int page, double score, {DateTime? at}) async {
    final all = records();
    final before = all[page];
    final record = HifzPageRecord(
      best: before == null || score > before.best ? score : before.best,
      last: score,
      attempts: (before?.attempts ?? 0) + 1,
      at: at ?? DateTime.now(),
    );
    all[page] = record;
    await _preferences.setString(
      _recordsKey,
      jsonEncode({for (final e in all.entries) '${e.key}': e.value.toJson()}),
    );
    return record;
  }
}
