import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tamanina/core/audio/audio_catalog.dart';
import 'package:tamanina/core/audio/audio_library.dart';
import 'package:tamanina/features/prayer_times/ui/screens/adhan_screen.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.abdalluh.tamanina/adhan_alarms');
  late List<String> calls;
  late Map<String, Object> status;
  late List<double> levels;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    // Screen tests should not depend on loading the catalog.
    debugCatalog = AudioCatalog.fallback;
    calls = [];
    levels = [];
    status = {'playing': true, 'positionMs': 20000, 'durationMs': 154000};
    binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      calls.add(call.method);
      if (call.method == 'pause' || call.method == 'resume') {
        status['playing'] = call.method == 'resume';
        status['paused'] = call.method == 'pause';
        return true;
      }
      if (call.method == 'seek') {
        status['positionMs'] = call.arguments as int;
        return true;
      }
      if (call.method == 'setAlarmVolume') return true;
      if (call.method == 'setVolume') {
        final level = call.arguments as double;
        levels.add(level);
        status['volume'] = level;
        return true;
      }
      return call.method == 'status' ? status : null;
    });
  });

  tearDown(() {
    debugCatalog = null;
    binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null);
  });

  void scenario(String name, Future<void> Function(WidgetTester tester) body) {
    testWidgets(name, (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      try {
        await body(tester);
        await tester.pumpWidget(const SizedBox());
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });
  }

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: AdhanScreen(
          args: AdhanScreenArgs(
            prayerNameArabic: 'الفجر',
            prayerName: 'Fajr',
            isFajr: true,
            followNative: true,
          ),
        ),
      ),
    );
    // The screen loads the catalog first, which uses real asynchronous I/O.
    for (var i = 0; i < 40 && !calls.contains('status'); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
    }
    await tester.pump(const Duration(milliseconds: 400));
  }

  scenario('follows the Android playback without starting its own', (
    tester,
  ) async {
    await open(tester);
    expect(calls, contains('status'));
    expect(calls, contains('setAlarmVolumeKeys'));
    expect(calls, isNot(contains('stop')));
    await tester.tap(find.byTooltip('Lower volume'));
    await tester.pump();
    expect(levels, [0.9]);
    expect(find.text('Adhan volume 90%'), findsOneWidget);
  });

  scenario('a pause holds the adhan instead of ending it', (tester) async {
    await open(tester);
    await tester.tap(find.byTooltip('Pause adhan'));
    await tester.pump(const Duration(seconds: 1));
    expect(calls, contains('pause'));
    expect(find.text('Supplication After Adhan'), findsNothing);
    expect(find.byTooltip('Lower volume'), findsOneWidget);

    await tester.tap(find.byTooltip('Resume adhan'));
    await tester.pump(const Duration(seconds: 1));
    expect(calls, contains('resume'));
    expect(find.byTooltip('Pause adhan'), findsOneWidget);
    expect(calls, isNot(contains('stop')));
  });

  scenario('a pause from the notification shows on the screen', (tester) async {
    await open(tester);
    status = {...status, 'playing': false, 'paused': true, 'active': true};
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(find.byTooltip('Resume adhan'), findsOneWidget);
    expect(find.text('Supplication After Adhan'), findsNothing);
  });

  scenario('an adhan that is still loading is not treated as finished', (
    tester,
  ) async {
    AdhanScreen.followGrace = Duration.zero;
    addTearDown(() => AdhanScreen.followGrace = const Duration(seconds: 6));
    status = {'playing': false, 'active': true, 'positionMs': 0};
    await open(tester);
    expect(find.text('Supplication After Adhan'), findsNothing);
    expect(find.text('Starting Adhan…'), findsOneWidget);
  });

  scenario('seeking moves the Android playback', (tester) async {
    await open(tester);
    await tester.tap(find.byTooltip('Forward 10 seconds'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(status['positionMs'], 30000);
    await tester.tap(find.byTooltip('Back 10 seconds'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(status['positionMs'], 20000);
  });

  scenario('a low alarm volume is pointed out and can be raised', (
    tester,
  ) async {
    status = {...status, 'alarmVolume': 1, 'alarmVolumeMax': 15};
    await open(tester);
    await tester.tap(find.text('Raise it'));
    await tester.pump();
    expect(calls, contains('setAlarmVolume'));
  });

  scenario('dismissing stops the service and leaves the lock screen', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 2400);
    addTearDown(tester.view.reset);
    await open(tester);
    await tester.tap(find.text('Dismiss Adhan'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(calls, containsAllInOrder(['stop', 'closeOverLockScreen']));
  });

  scenario('an adhan that already ended shows the completed state', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 2400);
    addTearDown(tester.view.reset);
    status = {'playing': false, 'positionMs': 0, 'durationMs': 0};
    AdhanScreen.followGrace = Duration.zero;
    addTearDown(() => AdhanScreen.followGrace = const Duration(seconds: 6));
    await open(tester);
    expect(find.text('Supplication After Adhan'), findsOneWidget);
    expect(find.text('Done'), findsOneWidget);
    expect(find.byTooltip('Lower volume'), findsNothing);
  });
}
