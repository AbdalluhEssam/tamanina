# Recitation test (اختبار الحفظ)

The user recites a Mushaf page from memory. The words are veiled and appear as the system speech
recognizer hears them. Wrong or skipped words turn red. Tapping a word plays the correct reading.

Architecture (data flow, the aligner, session handling): [lib/features/hifz/README.md](../../lib/features/hifz/README.md).

## Limits

State these in the UI and in store text.

- System recognizers return unvowelled modern spelling. The test finds **wrong, skipped and added
  words**. It cannot judge tashkeel, madd, ghunna or other tajweed.
- Lenient matching (default) accepts a one-letter difference in words of five letters or more
  (الذين / الذي). "Strict" halves that tolerance.
- Android ends a recognizer session at each pause and iOS after about a minute. The cubit restarts
  sessions and starts each one from the next unsaid word.

## Entry points

- Home: "اختبر حفظك" opens the recall screen and shows the current recitation streak when active.
- Quran tab: card "اختبر حفظك" (`AppRoutes.hifz`, `/hifz`).
- Mushaf reader menu: "اختبر حفظ الصفحة". It stops the recitation first, since the microphone
  would hear it, then opens `HifzScreen(initialPage: page)`.

## Code map

All paths under `lib/features/hifz/`.

| Path | Role |
|---|---|
| `data/hifz_lexicon.dart` | Splits every verse into Mushaf words and pairs each with its modern spelling |
| `data/hifz_arabic.dart` | Arabic normalisation for matching |
| `data/hifz_speech.dart` | `HifzSpeech` interface and `SystemHifzSpeech` (`speech_to_text`) |
| `data/hifz_audio.dart` | `HifzClipPlayer` interface and `HifzAudio`: word clips cached on disk, verse fallback |
| `data/hifz_progress_store.dart` | `HifzStore` (SharedPreferences): settings and per-page records |
| `domain/hifz_aligner.dart` | Pure-Dart checker: edit distance with skips, extras, splits, merges |
| `ui/cubit/hifz_cubit.dart`, `hifz_state.dart` | Session control and state (`HifzPhase`, `HifzProblem`, `HifzSummary`) |
| `ui/screens/hifz_screen.dart` | The screen |
| `ui/widgets/` | `hifz_page_text`, `hifz_word_chip`, `hifz_controls`, `hifz_sheets`, `hifz_style` |

`HifzSpeech` and `HifzClipPlayer` are interfaces so the recognizer can be replaced (a Whisper
endpoint, an on-device Quran model) without touching the rest.

## Stored on the device

`HifzStore` keys in SharedPreferences:

| Key | Value |
|---|---|
| `hifz_records_v1` | JSON map page → `{best, last, attempts, at}`; scores are 0..1, the share of words right the first time |
| `hifz_strict` | Strict matching on or off |
| `hifz_show_heard` | Show what the recognizer heard |
| `hifz_mic_explained` | The microphone explanation was accepted |
| `hifz_last_page` | Last page tested |

Voice is never recorded, kept or uploaded by the app.

## Platform and privacy setup

| Item | Where |
|---|---|
| `speech_to_text: '>=7.3.0 <7.5.0'` (7.5+ needs Flutter 3.44) | `pubspec.yaml` |
| `RECORD_AUDIO` and the `android.speech.RecognitionService` `<queries>` entry (without it Android 11+ reports speech recognition as missing) | `android/app/src/main/AndroidManifest.xml` |
| `NSMicrophoneUsageDescription`, `NSSpeechRecognitionUsageDescription` | `ios/Runner/Info.plist` and `ios/Runner/ar.lproj/InfoPlist.strings` |
| iOS microphone permission strategy used before initializing speech recognition | `ios/Podfile` (`PERMISSION_MICROPHONE=1`) |
| Microphone and speech-recognition section, AR and EN | `lib/features/legal/ui/screens/privacy_policy_screen.dart`, `website/privacy.html` |

The platform recognizer (Google on Android, Apple on iOS) may send audio over the internet under
its own terms. The word audio comes from `audio.qurancdn.com`. See [data.md](data.md).

Hifz is free to use in the app. Starting a recitation does not require credits, a paid speech
API key, or a Tamanina transcription server. The system speech service controls availability
and usage limits, and recognition may need internet access. Text matching and progress are local.
Speech failures distinguish permission, microphone input, Arabic availability, and reported
network errors. Debug builds log the platform error code without including recitation text.

Android requests `ar-SA` when its locale list only includes offline languages or times out.
The iOS simulator uses a 44.1 kHz capture rate. A physical iPhone negotiates its capture rate
with the audio system and retries at 44.1 kHz if the speech plugin cannot start the audio input.
