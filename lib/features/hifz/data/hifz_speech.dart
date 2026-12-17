import 'dart:async';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Why speech recognition could not start.
enum HifzSpeechSetup {
  ready,

  /// The microphone or speech recognition permission was refused.
  denied,

  /// The device has no speech recognition service (no Google app, for one).
  unavailable,

  /// The recognizer is there but offers no Arabic.
  noArabic,
}

/// How a listening session ended.
enum HifzSpeechEnd {
  /// The recognizer finished by itself (silence, time limit) or was stopped.
  done,

  /// The recognizer failed; [HifzSpeech.lastError] says how.
  error,

  denied,
  noArabic,
  microphoneUnavailable,
  networkUnavailable,
}

/// What the recitation checker needs from a speech recognizer, so the engine
/// can be swapped (for a server model, for one) without touching the checker.
abstract class HifzSpeech {
  /// Asks for permissions, finds an Arabic voice and gets ready to listen.
  Future<HifzSpeechSetup> prepare();

  /// Listens until the recognizer stops, calling [onResult] with everything it
  /// has heard since this call began each time its guess changes.
  Future<void> start({
    required void Function(String text, bool isFinal) onResult,
    required void Function(double level) onLevel,
    required void Function(HifzSpeechEnd end) onEnd,
  });

  /// Stops listening; the recognizer sends a final result first.
  Future<void> stop();

  /// Stops listening and drops what was heard.
  Future<void> cancel();

  /// The recognizer's own description of the last failure, for diagnostics.
  String? get lastError;

  /// True when recognition runs on the phone, so audio goes nowhere.
  bool get onDevice;

  Future<void> dispose();
}

/// [HifzSpeech] on the system recognizer (Google on Android, Apple on iOS).
class SystemHifzSpeech implements HifzSpeech {
  SystemHifzSpeech([SpeechToText? engine]) : _speech = engine ?? SpeechToText();

  final SpeechToText _speech;
  String? _locale;
  String? _lastError;
  int _session = 0;
  void Function(HifzSpeechEnd)? _onEnd;
  Timer? _startTimeout;
  Timer? _doneTimer;
  int? _sampleRate;
  bool _recoveringInput = false;

  bool get _android =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  bool get _ios => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  @override
  String? get lastError => _lastError;

  @override
  bool get onDevice => false;

  /// The Arabic locale to listen in: Saudi Arabic when offered (the closest to
  /// Quranic pronunciation the recognizers have), else any Arabic.
  @visibleForTesting
  static String? pickLocale(Iterable<String> ids) {
    final arabic = [
      for (final id in ids)
        if (id.toLowerCase().split(RegExp('[-_]')).first == 'ar') id,
    ];
    if (arabic.isEmpty) return null;
    for (final preferred in ['ar_sa', 'ar-sa']) {
      for (final id in arabic) {
        if (id.toLowerCase() == preferred) return id;
      }
    }
    return arabic.first;
  }

  @override
  Future<HifzSpeechSetup> prepare() async {
    _lastError = null;
    try {
      // iOS can retain speech authorization after microphone access is refused.
      if (_ios && !(await Permission.microphone.request()).isGranted) {
        return HifzSpeechSetup.denied;
      }
      final ready = await _speech.initialize(
        finalTimeout: const Duration(milliseconds: 700),
        options: _android ? [SpeechToText.androidNoBluetooth] : null,
      );
      final permitted = await _speech.hasPermission;
      if (!ready || !permitted) {
        return permitted ? HifzSpeechSetup.unavailable : HifzSpeechSetup.denied;
      }
      if (_locale == null) {
        final locales = await _speech.locales().timeout(
          const Duration(seconds: 2),
          onTimeout: () => [],
        );
        _locale = pickLocale(locales.map((l) => l.localeId));
        // Android can report only on-device languages or omit a response.
        // Ask the system recognizer for Arabic explicitly in either case.
        if (_android) _locale ??= 'ar-SA';
      }
      if (_ios && _sampleRate == null) {
        // The simulator can report a 48 kHz session with a 44.1 kHz input.
        // Keep automatic hardware negotiation as the default on devices.
        _sampleRate = await DeviceInfoPlugin().iosInfo.then(
          (device) => device.isPhysicalDevice ? 0 : 44100,
          onError: (Object _) => 0,
        );
      }
      return _locale == null ? HifzSpeechSetup.noArabic : HifzSpeechSetup.ready;
    } catch (error) {
      _lastError = '$error';
      return HifzSpeechSetup.unavailable;
    }
  }

  void _onStatus(String status) {
    if (_onEnd == null || _recoveringInput) return;
    if (status == SpeechToText.listeningStatus) _startTimeout?.cancel();
    if (status == SpeechToText.doneStatus) {
      // On iOS a failed task can send done before its error callback.
      _doneTimer?.cancel();
      _doneTimer = Timer(
        const Duration(milliseconds: 120),
        () => _finish(HifzSpeechEnd.done),
      );
    }
  }

  void _onError(SpeechRecognitionError error) {
    if (_onEnd == null || _recoveringInput) return;
    _lastError = error.errorMsg;
    if (!error.permanent) return;
    if (kDebugMode) debugPrint('Hifz recognizer: ${error.errorMsg}');
    if (_ios && error.errorMsg == 'error_listen_failed' && _sampleRate == 0) {
      _sampleRate = 44100;
      _recoveringInput = true;
      _startTimeout?.cancel();
      _doneTimer?.cancel();
      // Allow the failed native audio task to send its final events first.
      _doneTimer = Timer(
        const Duration(milliseconds: 900),
        () => _finish(HifzSpeechEnd.error),
      );
      return;
    }
    _finish(switch (error.errorMsg) {
      'error_no_match' || 'error_speech_timeout' => HifzSpeechEnd.done,
      'error_permission' ||
      'error_speech_recognizer_request_not_authorized' => HifzSpeechEnd.denied,
      'error_language_not_supported' ||
      'error_language_unavailable' => HifzSpeechEnd.noArabic,
      'error_audio_error' ||
      'error_listen_failed' => HifzSpeechEnd.microphoneUnavailable,
      'error_network' ||
      'error_network_timeout' => HifzSpeechEnd.networkUnavailable,
      _ => HifzSpeechEnd.error,
    });
  }

  void _finish(HifzSpeechEnd end) {
    final callback = _onEnd;
    _clearSession();
    callback?.call(end);
  }

  void _clearSession() {
    _onEnd = null;
    _recoveringInput = false;
    _startTimeout?.cancel();
    _doneTimer?.cancel();
  }

  @override
  Future<void> start({
    required void Function(String text, bool isFinal) onResult,
    required void Function(double level) onLevel,
    required void Function(HifzSpeechEnd end) onEnd,
  }) async {
    final session = ++_session;
    _clearSession();
    _onEnd = onEnd;
    _lastError = null;
    // SpeechToText is shared and initialize only registers callbacks once.
    _speech.statusListener = _onStatus;
    _speech.errorListener = _onError;
    _startTimeout = Timer(const Duration(seconds: 5), () {
      _lastError = 'error_listen_start_timeout';
      _finish(HifzSpeechEnd.error);
      unawaited(cancel());
    });
    var minLevel = 0.0, maxLevel = 1.0;
    try {
      await _speech.listen(
        onResult: (result) {
          if (session == _session && _onEnd != null) {
            onResult(result.recognizedWords, result.finalResult);
          }
        },
        onSoundLevelChange: (level) {
          if (session != _session || _onEnd == null) return;
          // Android reports about -2..10, iOS decibels; follow what was seen.
          if (level < minLevel) minLevel = level;
          if (level > maxLevel) maxLevel = level;
          final span = maxLevel - minLevel;
          onLevel(span <= 0 ? 0 : ((level - minLevel) / span).clamp(0.0, 1.0));
        },
        listenOptions: SpeechListenOptions(
          partialResults: true,
          cancelOnError: false,
          // The platform caps a session anyway (about a minute); the checker
          // starts a new one when this ends.
          listenFor: const Duration(minutes: 5),
          pauseFor: const Duration(seconds: 12),
          localeId: _locale,
          sampleRate: _sampleRate ?? 0,
          listenMode: ListenMode.dictation,
        ),
      );
    } catch (error) {
      if (session != _session || _onEnd == null) return;
      _lastError = '$error';
      _finish(HifzSpeechEnd.error);
    }
  }

  @override
  Future<void> stop() async {
    if (_speech.statusListener != _onStatus) return;
    try {
      await _speech.stop();
    } catch (_) {}
  }

  @override
  Future<void> cancel() async {
    _session++;
    _clearSession();
    if (_speech.statusListener != _onStatus) return;
    try {
      await _speech.cancel();
    } catch (_) {}
  }

  @override
  Future<void> dispose() async {
    await cancel();
    if (_speech.statusListener == _onStatus) {
      _speech.statusListener = null;
      _speech.errorListener = null;
    }
  }
}
