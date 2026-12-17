# Hifz (recitation test)

Recite a Mushaf page from memory. The words are veiled and appear as the speech
recognizer hears them; wrong or skipped words turn red, and tapping one plays
the correct reading.

## How it works

```
SystemHifzSpeech (speech_to_text)         HifzClipPlayer (just_audio)
        │ partial/final text per session          ▲ word / verse recording
        ▼                                         │
   HifzCubit ── HifzAligner ── HifzPageContent ───┘
        │        (pure Dart)     (HifzLexicon)
        ▼
 HifzScreen → HifzPageText → HifzWordChip
```

- `data/hifz_lexicon.dart` splits every verse of `quran_sharif` into Mushaf words
  and pairs each with its modern spelling from `assets/data/hifz_words.txt`
  (`tool/build_hifz_words.py`, Quran.com `text_imlaei` = Tanzil, CC BY 3.0).
  Recognizers return "الصلاة", the Mushaf spells "ٱلصَّلَوٰةَ", so matching uses the
  modern spelling. The package text starts the first verse of surahs 2–114 (except
  9) with the basmala, which is dropped. Verse 37:130 has a different word split
  and falls back to the Mushaf letters (looser match, no word recording).
- `domain/hifz_aligner.dart` is the checker. Every partial result re-aligns the
  session's whole text with the expected words (edit distance with skips, extras,
  splits and merges). A word is revealed when it matches, marked wrong only once
  the recitation has moved past it (or the recognizer finalised), and never
  un-settled. Extras and repeats are free. The session start moves forward as
  words settle, so long sessions stay cheap.
- Sessions are short (Android ends one at each pause, iOS after about a minute);
  `HifzCubit` restarts them and starts each from the next unsaid word.
- Word recordings: `https://audio.qurancdn.com/wbw/SSS_AAA_WWW.mp3`, cached under
  Application Support; falls back to the verse recording (`RecitationStore`).
- `HifzSpeech` / `HifzClipPlayer` are interfaces so the recognizer can be replaced
  (a Whisper endpoint, an on-device Quran model) without touching the rest.

## Limits (say so in the UI, keep saying so)

System recognizers return unvowelled modern spelling. The test finds wrong,
skipped and added words. It cannot judge tashkeel, madd, ghunna or other tajweed.
Lenient matching accepts one-letter differences in words of five letters or more
(الذين/الذي); the "strict" setting halves that.

## Tests

`test/hifz_aligner_test.dart` (corpus-wide: every page recited correctly, streamed
partials never mark a correct word wrong), `test/hifz_cubit_test.dart`
(fake recognizer), `test/hifz_screen_test.dart`. Set `HIFZ_SHOTS=<dir>` to write
screenshots of the screen states.
