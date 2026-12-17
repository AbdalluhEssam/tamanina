import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:audio_session/audio_session.dart';
import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';

import '../../../../core/audio/audio_catalog.dart';
import '../../../../core/audio/audio_library.dart';
import '../../../../core/services/adhan_native_bridge.dart';
import '../../../../core/services/app_audio_player.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/services/service_locator.dart';
import '../../../../core/settings/settings_repository.dart';
import '../../../../core/widgets/tamanina_ui.dart';

/// Arguments for navigating to [AdhanScreen].
class AdhanScreenArgs {
  const AdhanScreenArgs({
    this.prayerNameArabic = 'الصلاة',
    this.prayerName = 'Prayer',
    this.isFajr = false,
    this.followNative = false,
  });

  final String prayerNameArabic;
  final String prayerName;
  final bool isFajr;

  /// True when Android is already playing the adhan from its background
  /// service. The screen then follows that playback instead of playing again.
  final bool followNative;
}

// ─────────────────────────── Adhan Phrase Data ───────────────────────────────

class _AdhanPhrase {
  const _AdhanPhrase({
    required this.arabic,
    required this.transliteration,
    required this.startSec,
    required this.endSec,
  });

  final String arabic;
  final String transliteration;
  final double startSec;
  final double endSec;

  List<String> get words =>
      arabic.split(' ').where((w) => w.trim().isNotEmpty).toList();

  double get duration => (endSec - startSec).clamp(0.1, 999.0);
}

// Timestamps synchronized with assets/audio/adhan/adhan_local.mp3 (154.02 seconds)
const _standardAdhanPhrases = [
  _AdhanPhrase(
    arabic: 'اللَّهُ أَكْبَرُ اللَّهُ أَكْبَرُ',
    transliteration: 'Allahu Akbar, Allahu Akbar',
    startSec: 0.0,
    endSec: 16.5,
  ),
  _AdhanPhrase(
    arabic: 'اللَّهُ أَكْبَرُ اللَّهُ أَكْبَرُ',
    transliteration: 'Allahu Akbar, Allahu Akbar',
    startSec: 17.5,
    endSec: 30.8,
  ),
  _AdhanPhrase(
    arabic: 'أَشْهَدُ أَنْ لَا إِلَهَ إِلَّا اللَّهُ',
    transliteration: 'Ashhadu an la ilaha illa Allah',
    startSec: 31.5,
    endSec: 43.0,
  ),
  _AdhanPhrase(
    arabic: 'أَشْهَدُ أَنْ لَا إِلَهَ إِلَّا اللَّهُ',
    transliteration: 'Ashhadu an la ilaha illa Allah',
    startSec: 43.7,
    endSec: 57.5,
  ),
  _AdhanPhrase(
    arabic: 'أَشْهَدُ أَنَّ مُحَمَّدًا رَسُولُ اللَّهِ',
    transliteration: 'Ashhadu anna Muhammadan rasulullah',
    startSec: 58.5,
    endSec: 69.0,
  ),
  _AdhanPhrase(
    arabic: 'أَشْهَدُ أَنَّ مُحَمَّدًا رَسُولُ اللَّهِ',
    transliteration: 'Ashhadu anna Muhammadan rasulullah',
    startSec: 69.8,
    endSec: 81.5,
  ),
  _AdhanPhrase(
    arabic: 'حَيَّ عَلَى الصَّلَاةِ',
    transliteration: 'Hayya alas-salah',
    startSec: 82.5,
    endSec: 91.0,
  ),
  _AdhanPhrase(
    arabic: 'حَيَّ عَلَى الصَّلَاةِ',
    transliteration: 'Hayya alas-salah',
    startSec: 91.8,
    endSec: 101.5,
  ),
  _AdhanPhrase(
    arabic: 'حَيَّ عَلَى الْفَلَاحِ',
    transliteration: 'Hayya alal-falah',
    startSec: 102.2,
    endSec: 111.8,
  ),
  _AdhanPhrase(
    arabic: 'حَيَّ عَلَى الْفَلَاحِ',
    transliteration: 'Hayya alal-falah',
    startSec: 112.5,
    endSec: 122.5,
  ),
  _AdhanPhrase(
    arabic: 'اللَّهُ أَكْبَرُ اللَّهُ أَكْبَرُ',
    transliteration: 'Allahu Akbar, Allahu Akbar',
    startSec: 123.2,
    endSec: 137.8,
  ),
  _AdhanPhrase(
    arabic: 'لَا إِلَهَ إِلَّا اللَّهُ',
    transliteration: 'La ilaha illa Allah',
    startSec: 138.2,
    endSec: 153.5,
  ),
];

// Fajr additions
const _fajrExtraPhrases = [
  _AdhanPhrase(
    arabic: 'الصَّلَاةُ خَيْرٌ مِنَ النَّوْمِ',
    transliteration: 'As-salatu khayrun min an-nawm',
    startSec: 122.8,
    endSec: 130.0,
  ),
  _AdhanPhrase(
    arabic: 'الصَّلَاةُ خَيْرٌ مِنَ النَّوْمِ',
    transliteration: 'As-salatu khayrun min an-nawm',
    startSec: 130.2,
    endSec: 138.0,
  ),
];

// ─────────────────────────── Star Field ──────────────────────────────────────

class _StarParticle {
  _StarParticle(math.Random rng)
    : x = rng.nextDouble(),
      y = rng.nextDouble(),
      r = rng.nextDouble() * 1.5 + 0.6,
      blink = rng.nextDouble() * math.pi * 2;

  final double x, y, r, blink;
}

class _StarField extends StatefulWidget {
  const _StarField({this.count = 70});
  final int count;

  @override
  State<_StarField> createState() => _StarFieldState();
}

class _StarFieldState extends State<_StarField>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final List<_StarParticle> _stars;

  @override
  void initState() {
    super.initState();
    final rng = math.Random(19);
    _stars = List.generate(widget.count, (_) => _StarParticle(rng));
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, _) => CustomPaint(
        painter: _StarPainter(_stars, _ctrl.value),
        size: Size.infinite,
      ),
    );
  }
}

class _StarPainter extends CustomPainter {
  _StarPainter(this.stars, this.t);
  final List<_StarParticle> stars;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    for (final s in stars) {
      final alpha = (0.25 + 0.75 * math.sin(s.blink + t * math.pi * 2)).clamp(
        0.0,
        1.0,
      );
      paint.color = Colors.white.withValues(alpha: alpha);
      canvas.drawCircle(
        Offset(s.x * size.width, s.y * size.height),
        s.r,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_StarPainter old) => true;
}

// ─────────────────────────── Full Screen Adhan ───────────────────────────────

class AdhanScreen extends StatefulWidget {
  /// How long to wait for the Android alarm service to start playing before
  /// treating the adhan as finished.
  @visibleForTesting
  static Duration followGrace = const Duration(seconds: 6);

  const AdhanScreen({super.key, this.args = const AdhanScreenArgs()});

  final AdhanScreenArgs args;

  @override
  State<AdhanScreen> createState() => _AdhanScreenState();
}

class _AdhanScreenState extends State<AdhanScreen>
    with TickerProviderStateMixin {
  // ── Palette ────────────────────────────────────────────────────────────────
  static const _duskDeep = AppColors.backgroundDark;
  static const _lanternAmber = AppColors.darkAccent;
  static const _goldLight = Color(0xFFFEDC8A);
  static const _ivory = AppColors.textOnSurfaceDark;

  // ── Audio ──────────────────────────────────────────────────────────────────
  final _player = AppAudioPlayer();
  final _native = const AdhanNativeBridge();
  static int _lastVolumeOwner = 0;
  late final int _volumeOwner = ++_lastVolumeOwner;
  Timer? _followTimer;

  /// Opened by the Android alarm, possibly over the lock screen.
  late final bool _fromAlarm = widget.args.followNative && _native.supported;

  /// Mirrors the Android service. False once this screen plays the recording.
  late bool _following = _fromAlarm;
  bool _nativeStarted = false;
  final _followSince = DateTime.now();
  StreamSubscription<Duration>? _posSub;
  StreamSubscription<PlayerState>? _stateSub;
  final _position = ValueNotifier(Duration.zero);
  Duration _duration = Duration.zero;
  bool _paused = false;
  bool _seeking = false;
  double _volume = 1;

  /// The phone's alarm volume, which caps an adhan played by the service.
  double _alarmVolume = 1;
  bool _changingVolume = false;
  bool _alarmVolumeKeys = false;
  bool _dismissing = false;
  bool _audioLoaded = false;
  bool _loadingAudio = false;
  bool _audioError = false;
  bool _completed = false;

  // ── Phrases ────────────────────────────────────────────────────────────────
  late List<_AdhanPhrase> _phrases;
  bool _timed = true;
  File? _voiceFile;
  int _activePhraseIndex = 0;
  int _activeWordIndex = 0;
  final _scrollController = ScrollController();

  // ── Animation Controllers ──────────────────────────────────────────────────
  late final AnimationController _crescentCtrl;

  @override
  void initState() {
    super.initState();

    // Prepare phrase list
    if (widget.args.isFajr) {
      final list = List<_AdhanPhrase>.from(_standardAdhanPhrases);
      list.insertAll(list.length - 2, _fajrExtraPhrases);
      _phrases = list;
    } else {
      _phrases = _standardAdhanPhrases;
    }

    _crescentCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    );

    unawaited(_start());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _crescentCtrl.stop();
    } else if (!_crescentCtrl.isAnimating) {
      _crescentCtrl.repeat(reverse: true);
    }
  }

  Future<void> _start() async {
    if (_following) _routeAlarmVolumeKeys(true);
    await _resolveVoice();
    if (!mounted || _dismissing) return;
    if (_following) {
      _followNativePlayback();
    } else {
      unawaited(_initAudio());
    }
  }

  /// Uses the adhan voice the user chose. A downloaded voice highlights words
  /// only when its catalog entry has timings; otherwise the phrases are shown
  /// without highlighting, since another recording's timings would be wrong.
  Future<void> _resolveVoice() async {
    try {
      final id = sl.isRegistered<SettingsRepository>()
          ? sl<SettingsRepository>().currentSettings.adhanVoiceId
          : AdhanVoice.bundledId;
      final voice = (await loadAudioCatalog(network: false)).voice(id);
      if (voice.isBundled) return;
      final library = await AudioLibrary.open();
      final file = await library.installedAdhan(
        voice,
        isFajr: widget.args.isFajr,
      );
      if (file == null) return;
      final timings = voice.fileFor(isFajr: widget.args.isFajr)?.phrases;
      _voiceFile = file;
      if (timings != null && timings.length == _phrases.length) {
        _phrases = [
          for (final (i, phrase) in _phrases.indexed)
            _AdhanPhrase(
              arabic: phrase.arabic,
              transliteration: phrase.transliteration,
              startSec: timings[i].start,
              endSec: timings[i].end,
            ),
        ];
      } else {
        _timed = false;
        _activeWordIndex = -1;
      }
    } catch (_) {
      // Keep the bundled adhan.
    }
  }

  /// Mirrors the Android service's playback position on screen.
  void _followNativePlayback() {
    Future<void> poll() async {
      final status = await _native.status();
      if (!mounted || _dismissing || _completed) return;
      if (status.playing || status.paused) {
        final volume = _changingVolume ? _volume : status.volume;
        if (!_nativeStarted ||
            _volume != volume ||
            _paused != status.paused ||
            _duration != status.duration ||
            _alarmVolume != status.alarmVolume) {
          setState(() {
            _nativeStarted = true;
            _audioLoaded = true;
            _volume = volume;
            _paused = status.paused;
            _duration = status.duration;
            _alarmVolume = status.alarmVolume;
          });
        }
        _onPositionUpdated(status.position);
      } else if (!status.active) {
        // The alarm service may start a moment after the screen opens.
        if (!_nativeStarted &&
            DateTime.now().difference(_followSince) < AdhanScreen.followGrace) {
          return;
        }
        _followTimer?.cancel();
        _routeAlarmVolumeKeys(false);
        setState(() => _completed = true);
      }
    }

    unawaited(poll());
    _followTimer = Timer.periodic(
      const Duration(milliseconds: 300),
      (_) => unawaited(poll()),
    );
  }

  Future<void> _initAudio() async {
    if (_loadingAudio || _dismissing) return;
    setState(() {
      _loadingAudio = true;
      _audioError = false;
    });
    try {
      final session = await AudioSession.instance;
      await session.configure(const AudioSessionConfiguration.music());

      if (!mounted || _dismissing) return;
      final file = _voiceFile;
      if (file != null) {
        await _player.setFilePath(file.path);
      } else {
        await _player.setAsset(AdhanSound.local.assetPath);
      }
      final volume = sl.isRegistered<SettingsRepository>()
          ? sl<SettingsRepository>().currentSettings.adhanVolume.clamp(0.0, 1.0)
          : 1.0;
      await _player.setVolume(volume);
      if (!mounted || _dismissing) return;
      setState(() {
        _audioLoaded = true;
        _volume = volume;
        _duration = _player.duration ?? Duration.zero;
      });

      _posSub ??= _player.positionStream.listen(_onPositionUpdated);
      _stateSub ??= _player.playerStateStream.listen((state) {
        if (!mounted || _dismissing || _completed) return;
        if (state.processingState == ProcessingState.completed) {
          setState(() => _completed = true);
          unawaited(_player.stop());
          return;
        }
        // Also follows pauses made by the system, such as a phone call.
        final paused =
            !state.playing && state.processingState == ProcessingState.ready;
        if (paused != _paused) setState(() => _paused = paused);
      });

      await _player.play();
    } catch (_) {
      if (mounted) {
        setState(() {
          _audioLoaded = false;
          _audioError = true;
        });
      }
    } finally {
      _loadingAudio = false;
    }
  }

  void _onPositionUpdated(Duration pos) {
    if (!mounted || _dismissing || _completed) return;
    if (!_seeking) _position.value = pos;
    if (!_timed) return;
    final sec = pos.inMilliseconds / 1000.0;

    // Find active phrase
    int phraseIdx = 0;
    for (int i = 0; i < _phrases.length; i++) {
      if (sec >= _phrases[i].startSec) {
        phraseIdx = i;
      }
    }

    // Find active word inside active phrase
    final curPhrase = _phrases[phraseIdx];
    final words = curPhrase.words;
    int wordIdx = 0;
    if (words.isNotEmpty) {
      final elapsed = (sec - curPhrase.startSec).clamp(0.0, curPhrase.duration);
      final ratio = elapsed / curPhrase.duration;
      wordIdx = (ratio * words.length).floor().clamp(0, words.length - 1);
    }

    final phraseChanged = phraseIdx != _activePhraseIndex;
    final wordChanged = wordIdx != _activeWordIndex;

    if (phraseChanged || wordChanged) {
      setState(() {
        _activePhraseIndex = phraseIdx;
        _activeWordIndex = wordIdx;
      });

      if (phraseChanged) {
        _autoScroll(phraseIdx);
        HapticFeedback.lightImpact();
      }
    }
  }

  void _autoScroll(int index) {
    if (!_scrollController.hasClients) return;
    const itemHeight = 72.0;
    final target = ((index * itemHeight) - 80.0).clamp(
      0.0,
      _scrollController.position.maxScrollExtent,
    );
    if (MediaQuery.disableAnimationsOf(context)) {
      _scrollController.jumpTo(target);
      return;
    }
    _scrollController.animateTo(
      target,
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeInOut,
    );
  }

  void _routeAlarmVolumeKeys(bool enabled) {
    if (_alarmVolumeKeys == enabled) return;
    _alarmVolumeKeys = enabled;
    unawaited(
      _native.setAlarmVolumeKeys(owner: _volumeOwner, enabled: enabled),
    );
  }

  Future<void> _changeVolume(double step) async {
    if (_changingVolume || _dismissing) return;
    final target = ((_volume + step).clamp(0.0, 1.0) * 100).round() / 100;
    setState(() => _changingVolume = true);
    try {
      final bool changed;
      if (_following) {
        changed = await _native.setVolume(target);
      } else {
        await _player.setVolume(target);
        changed = true;
      }
      if (changed) _volume = target;
    } finally {
      if (mounted) setState(() => _changingVolume = false);
    }
  }

  Future<void> _togglePause() async {
    if (!_audioLoaded || _dismissing || _completed) return;
    final pause = !_paused;
    if (_following) {
      final done = await (pause ? _native.pause() : _native.resume());
      if (!done || !mounted) return;
    } else {
      // Completes only when playback ends, so it is not awaited.
      unawaited(pause ? _player.pause() : _player.play());
    }
    setState(() => _paused = pause);
  }

  Future<void> _seek(Duration target) async {
    if (!_audioLoaded || _dismissing || _completed) return;
    final position = target < Duration.zero
        ? Duration.zero
        : target > _duration
        ? _duration
        : target;
    _position.value = position;
    if (_following) {
      await _native.seek(position);
    } else {
      await _player.seek(position);
    }
    _seeking = false;
    _onPositionUpdated(position);
  }

  /// Plays the recording again from this screen after the adhan has ended.
  Future<void> _replay() async {
    if (_dismissing) return;
    _followTimer?.cancel();
    _position.value = Duration.zero;
    setState(() {
      _following = false;
      _completed = false;
      _audioLoaded = false;
      _paused = false;
      _activePhraseIndex = 0;
      _activeWordIndex = _timed ? 0 : -1;
    });
    await _initAudio();
  }

  Future<void> _raiseAlarmVolume() async {
    const level = AdhanNativeBridge.comfortableAlarmVolume;
    if (await _native.setAlarmVolume(level) && mounted) {
      setState(() => _alarmVolume = level);
    }
  }

  Future<void> _dismiss() async {
    if (_dismissing) return;
    _dismissing = true;
    _followTimer?.cancel();
    _routeAlarmVolumeKeys(false);
    try {
      if (_following && !_completed) await _native.stop();
      await _player.stop();
    } catch (_) {}
    if (!mounted) return;
    Navigator.of(context).pop();
    if (_fromAlarm) await _native.closeOverLockScreen();
  }

  @override
  void dispose() {
    _routeAlarmVolumeKeys(false);
    _followTimer?.cancel();
    _posSub?.cancel();
    _stateSub?.cancel();
    _player.dispose();
    _scrollController.dispose();
    _position.dispose();
    _crescentCtrl.dispose();
    super.dispose();
  }

  // ── UI Build ───────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppTheme.systemBars(Brightness.dark, _duskDeep),
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _dismiss();
        },
        child: Scaffold(
          backgroundColor: _duskDeep,
          body: Stack(
            fit: StackFit.expand,
            children: [
              // Atmospheric night sky gradient
              Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      AppColors.backgroundDark,
                      AppColors.surfaceDark,
                      AppColors.backgroundDark,
                    ],
                  ),
                ),
              ),

              // Twinkling stars
              if (!MediaQuery.disableAnimationsOf(context))
                const _StarField(count: 85),

              // Ambient golden dome glow at the bottom
              Positioned(
                bottom: -100,
                left: 0,
                right: 0,
                child: AnimatedBuilder(
                  animation: _crescentCtrl,
                  builder: (_, _) {
                    final opacity = 0.12 + 0.08 * _crescentCtrl.value;
                    return Container(
                      height: 280,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: _lanternAmber.withValues(alpha: opacity),
                            blurRadius: 160,
                            spreadRadius: 40,
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),

              // Main content
              SafeArea(
                child: Column(
                  children: [
                    _buildTopHeader(),
                    const SizedBox(height: 12),
                    _buildPrayerBanner(),
                    const SizedBox(height: 16),
                    Expanded(
                      child: _completed
                          ? _buildDuaAfterAdhan()
                          : _buildRecitationSection(),
                    ),
                    const SizedBox(height: 12),
                    if (!_completed) ...[
                      _buildAudioControls(),
                      const SizedBox(height: 8),
                    ],
                    _buildBottomDismissButton(),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Header & Banner ────────────────────────────────────────────────────────

  Widget _buildTopHeader() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              appText(context, 'طمأنينة', 'Tamanina'),
              style: const TextStyle(
                color: _goldLight,
                fontSize: 16,
                fontFamily: 'Tajawal',
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          IconButton.outlined(
            tooltip: appText(context, 'إغلاق', 'Close'),
            onPressed: _dismiss,
            style: IconButton.styleFrom(
              foregroundColor: _ivory,
              side: BorderSide(color: _ivory.withValues(alpha: .25)),
            ),
            icon: Icon(
              platformIcon(context, Icons.close, CupertinoIcons.xmark),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPrayerBanner() {
    return Column(
      children: [
        if (MediaQuery.sizeOf(context).height >= 680)
          AnimatedBuilder(
            animation: _crescentCtrl,
            builder: (_, _) {
              final scale = 1.0 + 0.05 * _crescentCtrl.value;
              return Transform.scale(
                scale: scale,
                child: Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: _lanternAmber.withValues(
                          alpha: 0.25 + 0.15 * _crescentCtrl.value,
                        ),
                        blurRadius: 30,
                        spreadRadius: 4,
                      ),
                    ],
                  ),
                  child: const Center(
                    child: Text(
                      '☽',
                      style: TextStyle(
                        fontSize: 54,
                        color: _lanternAmber,
                        height: 1.0,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        const SizedBox(height: 8),
        Text(
          appText(
            context,
            'أَذَان ${widget.args.prayerNameArabic}',
            'Adhan ${widget.args.prayerName}',
          ),
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: _lanternAmber,
            fontSize: 26,
            fontFamily: 'Tajawal',
            fontWeight: FontWeight.bold,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          appText(
            context,
            'حَانَ الْآن وَقْتُ الصَّلَاة',
            'It is now prayer time',
          ),
          style: TextStyle(
            color: _ivory.withValues(alpha: 0.65),
            fontSize: 13,
            fontFamily: 'Tajawal',
          ),
        ),
      ],
    );
  }

  // ── Recitation with Word-by-Word Highlight ─────────────────────────────────

  Widget _buildRecitationSection() {
    final curPhrase = _phrases[_activePhraseIndex];
    final words = curPhrase.words;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: LayoutBuilder(
        builder: (context, constraints) => Column(
          children: [
            // Live Word-by-Word Focus Card
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: constraints.maxHeight * .68,
              ),
              child: SingleChildScrollView(
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 20),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 16,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    color: AppColors.surfaceDarkRaised.withValues(alpha: 0.85),
                    border: Border.all(
                      color: _lanternAmber.withValues(alpha: 0.35),
                      width: 1.2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: _lanternAmber.withValues(alpha: 0.12),
                        blurRadius: 24,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      // Ornament badge
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 30,
                            height: 1,
                            color: _lanternAmber.withValues(alpha: 0.5),
                          ),
                          const SizedBox(width: 8),
                          const Text(
                            '✦',
                            style: TextStyle(
                              color: _lanternAmber,
                              fontSize: 10,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            _timed
                                ? '${_activePhraseIndex + 1} / ${_phrases.length}'
                                : '${_phrases.length}',
                            style: const TextStyle(
                              color: _lanternAmber,
                              fontSize: 12,
                              fontFamily: 'Tajawal',
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Text(
                            '✦',
                            style: TextStyle(
                              color: _lanternAmber,
                              fontSize: 10,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            width: 30,
                            height: 1,
                            color: _lanternAmber.withValues(alpha: 0.5),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      // The animated words (karaoke style)
                      Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        runSpacing: 10,
                        children: List.generate(words.length, (wIdx) {
                          final isRecited = wIdx < _activeWordIndex;
                          final isCurrent = wIdx == _activeWordIndex;

                          return AnimatedContainer(
                            duration: const Duration(milliseconds: 250),
                            curve: Curves.easeOutBack,
                            padding: EdgeInsets.symmetric(
                              horizontal: isCurrent ? 10 : 4,
                              vertical: isCurrent ? 4 : 2,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              color: isCurrent
                                  ? _lanternAmber.withValues(alpha: 0.22)
                                  : Colors.transparent,
                              border: isCurrent
                                  ? Border.all(
                                      color: _lanternAmber.withValues(
                                        alpha: 0.6,
                                      ),
                                      width: 1.2,
                                    )
                                  : null,
                            ),
                            child: Text(
                              words[wIdx],
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontFamily: 'Amiri',
                                fontSize: isCurrent ? 26 : 22,
                                fontWeight: isCurrent
                                    ? FontWeight.bold
                                    : FontWeight.w600,
                                color: isCurrent
                                    ? _goldLight
                                    : isRecited
                                    ? _ivory
                                    : _ivory.withValues(alpha: 0.4),
                                shadows: isCurrent
                                    ? [
                                        Shadow(
                                          color: _lanternAmber.withValues(
                                            alpha: 0.8,
                                          ),
                                          blurRadius: 14,
                                        ),
                                      ]
                                    : null,
                              ),
                            ),
                          );
                        }),
                      ),
                      const SizedBox(height: 10),

                      // Transliteration
                      Text(
                        curPhrase.transliteration,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppColors.darkMuted,
                          fontSize: 12,
                          fontFamily: 'Tajawal',
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),

            // Auto-scrolling full playlist of Adhan phrases
            Expanded(
              child: ShaderMask(
                shaderCallback: (rect) {
                  return const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Colors.black,
                      Colors.black,
                      Colors.transparent,
                    ],
                    stops: [0.0, 0.1, 0.9, 1.0],
                  ).createShader(rect);
                },
                blendMode: BlendMode.dstIn,
                child: ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 8,
                  ),
                  itemCount: _phrases.length,
                  itemBuilder: (context, index) {
                    final p = _phrases[index];
                    final isActive = _timed && index == _activePhraseIndex;
                    final isDone = _timed && index < _activePhraseIndex;

                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 300),
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        color: isActive
                            ? _lanternAmber.withValues(alpha: 0.15)
                            : isDone
                            ? Colors.white.withValues(alpha: 0.03)
                            : Colors.transparent,
                        border: Border.all(
                          color: isActive
                              ? _lanternAmber.withValues(alpha: 0.4)
                              : Colors.transparent,
                        ),
                      ),
                      child: Row(
                        children: [
                          // Indicator dot or checkmark
                          Container(
                            width: 22,
                            height: 22,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: isActive
                                  ? _lanternAmber
                                  : isDone
                                  ? Colors.white.withValues(alpha: 0.2)
                                  : Colors.white.withValues(alpha: 0.08),
                            ),
                            child: Center(
                              child: isActive
                                  ? const Icon(
                                      Icons.volume_up,
                                      size: 13,
                                      color: _duskDeep,
                                    )
                                  : isDone
                                  ? const Icon(
                                      Icons.check,
                                      size: 12,
                                      color: _ivory,
                                    )
                                  : Text(
                                      '${index + 1}',
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: _ivory.withValues(alpha: 0.4),
                                      ),
                                    ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          // Phrase text
                          Expanded(
                            child: Text(
                              p.arabic,
                              style: TextStyle(
                                fontFamily: 'Amiri',
                                fontSize: isActive ? 18 : 15,
                                fontWeight: isActive
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                                color: isActive
                                    ? _goldLight
                                    : isDone
                                    ? _ivory.withValues(alpha: 0.75)
                                    : _ivory.withValues(alpha: 0.7),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Dua After Adhan (Displayed when completed) ────────────────────────────

  Widget _buildDuaAfterAdhan() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            color: AppColors.surfaceDarkRaised.withValues(alpha: 0.9),
            border: Border.all(
              color: _lanternAmber.withValues(alpha: 0.4),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: _lanternAmber.withValues(alpha: 0.15),
                blurRadius: 30,
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  color: _lanternAmber.withValues(alpha: 0.15),
                ),
                child: Text(
                  appText(
                    context,
                    'دُعَاءُ مَا بَعْدَ الأَذَان',
                    'Supplication After Adhan',
                  ),
                  style: const TextStyle(
                    color: _lanternAmber,
                    fontFamily: 'Tajawal',
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                '«اللَّهُمَّ رَبَّ هَذِهِ الدَّعْوَةِ التَّامَّةِ، وَالصَّلَاةِ الْقَائِمَةِ، آتِ مُحَمَّدًا الْوَسِيلَةَ وَالْفَضِيلَةَ، وَابْعَثْهُ مَقَامًا مَحْمُودًا الَّذِي وَعَدْتَهُ»',
                textAlign: TextAlign.center,
                textDirection: TextDirection.rtl,
                style: TextStyle(
                  color: _ivory,
                  fontFamily: 'Amiri',
                  fontSize: 20,
                  height: 1.8,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                appText(
                  context,
                  'حَلَّتْ لَهُ شَفَاعَتِي يَوْمَ الْقِيَامَةِ (صحيح البخاري)',
                  'Whoever says this, my intercession becomes guaranteed for him (Sahih Bukhari)',
                ),
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: _ivory.withValues(alpha: 0.5),
                  fontSize: 12,
                  fontFamily: 'Tajawal',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAudioControls() {
    if (_audioError) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          children: [
            Text(
              appText(context, 'تعذّر تشغيل الأذان.', 'Adhan could not play.'),
              style: const TextStyle(color: _ivory),
            ),
            TextButton(
              onPressed: _initAudio,
              style: TextButton.styleFrom(foregroundColor: _lanternAmber),
              child: Text(appText(context, 'إعادة المحاولة', 'Try again')),
            ),
          ],
        ),
      );
    }
    final canAdjust = _audioLoaded && !_changingVolume;
    final volume = MaterialLocalizations.of(
      context,
    ).formatDecimal((_volume * 100).round());
    final style = IconButton.styleFrom(
      foregroundColor: _ivory,
      disabledForegroundColor: _ivory.withValues(alpha: .35),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_following &&
              _audioLoaded &&
              _alarmVolume < AdhanNativeBridge.lowAlarmVolume)
            _buildLowAlarmNotice(),
          _buildProgress(),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                tooltip: appText(context, 'خفض الصوت', 'Lower volume'),
                style: style,
                onPressed: canAdjust && _volume > 0
                    ? () => _changeVolume(-.1)
                    : null,
                icon: Icon(
                  platformIcon(
                    context,
                    Icons.volume_down_rounded,
                    CupertinoIcons.speaker_1,
                  ),
                ),
              ),
              // Playback runs left to right in both languages.
              Row(
                textDirection: TextDirection.ltr,
                mainAxisSize: MainAxisSize.min,
                spacing: 12,
                children: [
                  IconButton(
                    tooltip: appText(
                      context,
                      'رجوع ١٠ ثوانٍ',
                      'Back 10 seconds',
                    ),
                    style: style,
                    onPressed: _audioLoaded
                        ? () => _seek(
                            _position.value - const Duration(seconds: 10),
                          )
                        : null,
                    icon: Icon(
                      platformIcon(
                        context,
                        Icons.replay_10_rounded,
                        CupertinoIcons.gobackward_10,
                      ),
                    ),
                  ),
                  IconButton.filled(
                    tooltip: _paused
                        ? appText(context, 'متابعة الأذان', 'Resume adhan')
                        : appText(context, 'إيقاف مؤقت', 'Pause adhan'),
                    style: IconButton.styleFrom(
                      backgroundColor: _lanternAmber,
                      foregroundColor: _duskDeep,
                      disabledBackgroundColor: _ivory.withValues(alpha: .12),
                      disabledForegroundColor: _ivory.withValues(alpha: .35),
                      fixedSize: const Size.square(60),
                      iconSize: 32,
                    ),
                    onPressed: _audioLoaded ? _togglePause : null,
                    icon: Icon(
                      _paused
                          ? platformIcon(
                              context,
                              Icons.play_arrow_rounded,
                              CupertinoIcons.play_fill,
                            )
                          : platformIcon(
                              context,
                              Icons.pause_rounded,
                              CupertinoIcons.pause_fill,
                            ),
                    ),
                  ),
                  IconButton(
                    tooltip: appText(
                      context,
                      'تقديم ١٠ ثوانٍ',
                      'Forward 10 seconds',
                    ),
                    style: style,
                    onPressed: _audioLoaded
                        ? () => _seek(
                            _position.value + const Duration(seconds: 10),
                          )
                        : null,
                    icon: Icon(
                      platformIcon(
                        context,
                        Icons.forward_10_rounded,
                        CupertinoIcons.goforward_10,
                      ),
                    ),
                  ),
                ],
              ),
              IconButton(
                tooltip: appText(context, 'رفع الصوت', 'Raise volume'),
                style: style,
                onPressed: canAdjust && _volume < 1
                    ? () => _changeVolume(.1)
                    : null,
                icon: Icon(
                  platformIcon(
                    context,
                    Icons.volume_up_rounded,
                    CupertinoIcons.speaker_3,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            _audioLoaded
                ? appText(
                    context,
                    'صوت الأذان $volume٪',
                    'Adhan volume $volume%',
                  )
                : appText(context, 'جارٍ تشغيل الأذان…', 'Starting Adhan…'),
            textAlign: TextAlign.center,
            style: TextStyle(
              color: _ivory.withValues(alpha: .75),
              fontSize: 13,
              fontFamily: 'Tajawal',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLowAlarmNotice() => Container(
    padding: const EdgeInsetsDirectional.fromSTEB(14, 4, 4, 4),
    margin: const EdgeInsets.only(bottom: 4),
    decoration: BoxDecoration(
      color: _lanternAmber.withValues(alpha: .14),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      children: [
        Expanded(
          child: Text(
            appText(
              context,
              'صوت المنبّه في الهاتف منخفض',
              'The phone’s alarm volume is low',
            ),
            style: const TextStyle(color: _ivory, fontSize: 13),
          ),
        ),
        TextButton(
          onPressed: _raiseAlarmVolume,
          style: TextButton.styleFrom(foregroundColor: _lanternAmber),
          child: Text(appText(context, 'ارفعه', 'Raise it')),
        ),
      ],
    ),
  );

  Widget _buildProgress() {
    final length = _duration.inMilliseconds.toDouble();
    String clock(Duration time) =>
        '${time.inMinutes}:${(time.inSeconds % 60).toString().padLeft(2, '0')}';
    final style = TextStyle(
      color: _ivory.withValues(alpha: .75),
      fontSize: 12,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return Directionality(
      textDirection: TextDirection.ltr,
      child: ValueListenableBuilder(
        valueListenable: _position,
        builder: (context, position, _) => Row(
          children: [
            Text(clock(position), style: style),
            Expanded(
              child: SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  trackHeight: 3,
                  activeTrackColor: _lanternAmber,
                  inactiveTrackColor: _ivory.withValues(alpha: .18),
                  disabledInactiveTrackColor: _ivory.withValues(alpha: .18),
                  thumbColor: _lanternAmber,
                  overlayColor: _lanternAmber.withValues(alpha: .16),
                  thumbShape: const RoundSliderThumbShape(
                    enabledThumbRadius: 6,
                  ),
                ),
                child: Slider(
                  max: length > 0 ? length : 1,
                  value: length > 0
                      ? position.inMilliseconds.toDouble().clamp(0, length)
                      : 0,
                  semanticFormatterCallback: (value) =>
                      clock(Duration(milliseconds: value.round())),
                  onChangeStart: (_) => _seeking = true,
                  onChanged: _audioLoaded && length > 0
                      ? (value) => _position.value = Duration(
                          milliseconds: value.round(),
                        )
                      : null,
                  onChangeEnd: (value) =>
                      _seek(Duration(milliseconds: value.round())),
                ),
              ),
            ),
            Text(clock(_duration), style: style),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomDismissButton() => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 24),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_completed)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: TextButton.icon(
              onPressed: _replay,
              style: TextButton.styleFrom(foregroundColor: _lanternAmber),
              icon: Icon(
                platformIcon(
                  context,
                  Icons.replay_rounded,
                  CupertinoIcons.arrow_counterclockwise,
                ),
              ),
              label: Text(
                appText(context, 'استمع للأذان مرة أخرى', 'Play adhan again'),
              ),
            ),
          ),
        // While the adhan sounds, pause is the main action and this one ends it.
        if (_completed)
          FilledButton(
            onPressed: _dismiss,
            style: FilledButton.styleFrom(
              backgroundColor: _lanternAmber,
              foregroundColor: _duskDeep,
              minimumSize: const Size.fromHeight(52),
            ),
            child: Text(appText(context, 'تم', 'Done')),
          )
        else
          OutlinedButton(
            onPressed: _dismiss,
            style: OutlinedButton.styleFrom(
              foregroundColor: _ivory,
              side: BorderSide(color: _ivory.withValues(alpha: .3)),
              minimumSize: const Size.fromHeight(50),
            ),
            child: Text(appText(context, 'إغلاق الأذان', 'Dismiss Adhan')),
          ),
      ],
    ),
  );
}
