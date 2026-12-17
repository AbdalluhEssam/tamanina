# Hifz testing

## Automated

```bash
flutter analyze lib/features/hifz test/hifz_aligner_test.dart test/hifz_cubit_test.dart test/hifz_screen_test.dart test/hifz_speech_test.dart test/support
flutter test test/hifz_aligner_test.dart test/hifz_cubit_test.dart test/hifz_screen_test.dart test/hifz_speech_test.dart
```

| File | Covers |
|---|---|
| `test/hifz_aligner_test.dart` | Corpus-wide: every page recited correctly; one wrong word per page is found and nothing else; streamed partials never mark a correct word wrong. Also skips, extras, split and merged words, strict vs lenient, basmala and isti'adha, long sessions |
| `test/hifz_cubit_test.dart` | Session flow with a fake recognizer: restarts, problems, summary, hints, retry |
| `test/hifz_screen_test.dart` | Screen states and the iOS page picker with Arabic digits and large text |
| `test/hifz_speech_test.dart` | Bounded Android locale lookup, callback routing after reopening and native error handling |
| `test/support/hifz_fakes.dart` | `FakeSpeech` and fake clip player |

Set `HIFZ_SHOTS=<dir>` when running `hifz_screen_test.dart` to write screenshots of the screen
states into `<dir>`.

The app opened Hifz from the Quran tab and revealed words from an Arabic sample played into the
microphone on the iPhone 17 Pro Max simulator (iOS 27.2) and the Pixel 9 Pro emulator (Android 16).
On Android, the sample was recognized after leaving and reopening Hifz.

On a Samsung SM-A225F (Android 13), a session on Al-Fatiha scored 29 of 29 words, and a second one was
recognizing words normally (16 of 29) when an app update closed it.

## Manual (real devices)

Done on the Samsung: recite a full page correctly. Everything else is open on Android, and nothing has
been tried on a physical iPhone:

- [ ] First launch: the microphone explanation, then the system permission prompts
- [ ] Permission denied, and permanently denied: `HifzProblem.denied` message
- [ ] No speech service, or no Arabic: `unavailable`, `noArabic`
- [ ] Offline behaviour and retry after a recognizer reports a network failure
- [ ] Recite a full page correctly: no word marked wrong, summary shown, record saved
- [ ] Skip a word, say a wrong word, add extra words, repeat a verse
- [ ] Pause for a while: the session restarts and continues from the next unsaid word (Android)
- [ ] Recite past about a minute (iOS cap)
- [ ] Long silence: listening stops with `silence`
- [ ] Tap a word: word clip plays; with no network: verse fallback; neither: `audioUnavailable`
- [ ] Open from the Mushaf reader while a recitation is playing: it stops, no audio overlap
- [ ] Leave the screen: the microphone is released
- [ ] Reopen the screen and start a new session: the next words appear as expected
- [ ] Strict vs lenient on real recitations; tune the thresholds
- [ ] Arabic and English, RTL, small screens, dark mode, larger system text
