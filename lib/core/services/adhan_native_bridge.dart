import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Playback state of the Android adhan service.
class NativeAdhanStatus {
  const NativeAdhanStatus({
    required this.playing,
    required this.position,
    required this.duration,
    this.volume = 1,
    this.paused = false,
    this.alarmVolume = 1,
    bool? active,
  }) : active = active ?? (playing || paused);

  static const idle = NativeAdhanStatus(
    playing: false,
    position: Duration.zero,
    duration: Duration.zero,
  );

  final bool playing;

  /// Paused by the user or by a short interruption such as a call.
  final bool paused;

  /// Whether the service holds an adhan: loading, playing or paused.
  final bool active;
  final Duration position;
  final Duration duration;

  /// Volume of this adhan, 0..1, within the phone's alarm volume.
  final double volume;

  /// The phone's alarm volume, 0..1. It caps how loud the adhan can be.
  final double alarmVolume;
}

/// Controls the adhan that Android plays from its background service, so the
/// full-screen adhan screen can follow it instead of starting a second player.
class AdhanNativeBridge {
  const AdhanNativeBridge();

  /// Below this share of the alarm volume the adhan is easy to miss.
  static const lowAlarmVolume = .35;

  /// The alarm volume set when the user accepts the offer to raise it.
  static const comfortableAlarmVolume = .7;

  static const _channel = MethodChannel('com.abdalluh.tamanina/adhan_alarms');

  bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<NativeAdhanStatus> status() async {
    if (!supported) return NativeAdhanStatus.idle;
    try {
      final data = await _channel.invokeMapMethod<String, Object?>('status');
      final alarmMax = (data?['alarmVolumeMax'] as int?) ?? 0;
      return NativeAdhanStatus(
        playing: data?['playing'] == true,
        paused: data?['paused'] == true,
        active: data?['active'] as bool?,
        alarmVolume: alarmMax > 0
            ? ((data?['alarmVolume'] as int?) ?? alarmMax) / alarmMax
            : 1,
        position: Duration(milliseconds: (data?['positionMs'] as int?) ?? 0),
        duration: Duration(milliseconds: (data?['durationMs'] as int?) ?? 0),
        volume: (data?['volume'] as num?)?.toDouble() ?? 1,
      );
    } on PlatformException {
      return NativeAdhanStatus.idle;
    } on MissingPluginException {
      return NativeAdhanStatus.idle;
    }
  }

  Future<void> stop() => _invoke('stop');

  Future<bool> pause() => _request('pause');

  Future<bool> resume() => _request('resume');

  Future<bool> seek(Duration position) =>
      _request('seek', position.inMilliseconds);

  Future<void> setAlarmVolumeKeys({
    required int owner,
    required bool enabled,
  }) => _invoke('setAlarmVolumeKeys', {'owner': owner, 'enabled': enabled});

  Future<bool> setVolume(double volume) => _request('setVolume', volume);

  /// Sets the phone's alarm volume, 0..1. Android keeps it above zero.
  Future<bool> setAlarmVolume(double volume) =>
      _request('setAlarmVolume', volume);

  /// Closes the app when it was opened over the lock screen by the adhan.
  Future<void> closeOverLockScreen() => _invoke('closeOverLockScreen');

  Future<bool> canUseFullScreenIntent() async {
    if (!supported) return true;
    try {
      return await _channel.invokeMethod<bool>('canUseFullScreenIntent') ??
          true;
    } on PlatformException {
      return true;
    } on MissingPluginException {
      return true;
    }
  }

  Future<void> openFullScreenIntentSettings() =>
      _invoke('openFullScreenIntentSettings');

  Future<void> openBatterySettings() => _invoke('openBatterySettings');

  /// Everything that decides whether the adhan can play, plus recent outcomes.
  Future<Map<String, Object?>?> diagnostics() async {
    if (!supported) return null;
    try {
      return await _channel.invokeMapMethod<String, Object?>('diagnostics');
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  /// Schedules an adhan about ten seconds from now to test the whole chain.
  Future<bool> scheduleTest({
    required String title,
    required String stopLabel,
    required String pauseLabel,
    required String resumeLabel,
    required double volume,
  }) => _request('scheduleTest', {
    'title': title,
    'stopLabel': stopLabel,
    'pauseLabel': pauseLabel,
    'resumeLabel': resumeLabel,
    'volume': volume,
  });

  /// Calls [method] and reports whether Android carried it out.
  Future<bool> _request(String method, [Object? arguments]) async {
    if (!supported) return false;
    try {
      return await _channel.invokeMethod<bool>(method, arguments) ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  Future<void> _invoke(String method, [Object? arguments]) async {
    if (!supported) return;
    try {
      await _channel.invokeMethod<void>(method, arguments);
    } on PlatformException {
      // The adhan may already have finished.
    } on MissingPluginException {
      // Not available in tests or on unsupported platforms.
    }
  }
}
