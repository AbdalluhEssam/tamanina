# Hifz handoff

Snapshot of the work in progress. Update or delete it as items close.

Everything is **uncommitted**. Nothing has been committed or pushed. Branch: `master`.

## Status

- Implemented: lexicon, aligner, speech and audio interfaces with system implementations, cubit,
  screen, widgets, progress store, routing, entry points, platform permissions, privacy text.
- Microphone fixes cover Arabic locale lookup, repeated screen entry, and iOS capture format.
  The iOS and Android simulators recognized words from an Arabic Al-Fatiha sample.
- The full Flutter test suite passes. The iOS simulator and Android debug builds succeed.
- Reciting Al-Fatiha works on a Samsung SM-A225F (Android 13). The other device scenarios in
  [testing.md](testing.md), a physical iPhone, and release builds remain open.
- No TODO or FIXME markers in the hifz code.

## Next steps

1. Work through the manual checklist in [testing.md](testing.md) on a real Android device and a
   real iPhone.
2. Tune lenient vs strict matching against real recitations.
3. Update the App Store privacy labels and the Google Play data-safety form (microphone and speech
   recognition). The in-app policy and the website already cover it.

## Git state

New (untracked):

- `lib/features/hifz/`
- `assets/data/hifz_words.txt`
- `tool/build_hifz_words.py`
- `test/hifz_aligner_test.dart`, `test/hifz_cubit_test.dart`, `test/hifz_screen_test.dart`, `test/hifz_speech_test.dart`,
  `test/support/`
- `docs/`

Modified, hifz integration:

- `pubspec.yaml`, `pubspec.lock`, `ios/Podfile.lock`
- `android/app/src/main/AndroidManifest.xml`
- `ios/Runner/Info.plist`, `ios/Runner/ar.lproj/InfoPlist.strings`
- `lib/core/constants/app_constants.dart`, `lib/core/routing/app_router.dart`
- `lib/features/quran/ui/screens/quran_tab_screen.dart`
- `lib/features/quran/ui/screens/simple_mushaf_page_screen.dart`
- `lib/features/quran/data/services/recitation_playback.dart` (`stopIfRunning()`)
- `lib/features/legal/ui/screens/privacy_policy_screen.dart`, `website/privacy.html`
- `README.md` (link to `docs/`)

Modified, **not hifz-related**. Review `git diff` and keep them out of the hifz commit:

- `test/debug_chatbot_test.dart`
- `test/integration/prayer_scheduling_test.dart`
- `test/mushaf_geometry_test.dart`
- `test/services/prayer_service_test.dart`
- `test/widget_test.dart`
- `test/widgets/home_screen_test.dart`

## Environment note

The disk filled up in the previous session and the build caches were cleared (Xcode DerivedData,
Gradle, `~/.cache`, `~/Library/Caches`, npm, CocoaPods repos). The first builds will be slow. If
dependencies fail to resolve, run `flutter pub get --enforce-lockfile` and, for iOS, `pod install` in
`ios/`. `pod install` clones `firebase-ios-sdk` once per Firebase pod and can hang on a slow connection;
`git config http.lowSpeedLimit` and `http.lowSpeedTime` make it fail and retry instead.
