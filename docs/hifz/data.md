# Hifz data

## `assets/data/hifz_words.txt`

Recognizers return modern spelling ("الصلاة", "صراط"). The Mushaf text uses Uthmani spelling
("ٱلصَّلَوٰةَ", "صِرَٰطَ"). The checker compares what it hears with this file instead of the Uthmani
letters.

- One line per verse (6236 lines), UTF-8, vowel marks removed.
- Format: `<surah>:<ayah>\t<word>|<word>| ...`. Mushaf words are separated by `|`. One Mushaf word
  may hold several modern words ("يا أيها"), separated by a space.
- Example: `1:2\tالحمد|لله|رب|العالمين`.

## Rebuilding it

```bash
python3 tool/build_hifz_words.py [cache_dir]
```

Run from the repo root. `cache_dir` keeps the raw API pages so a rerun does not hit the network.
Source: Quran.com API v4, `text_imlaei` (Tanzil simple text), word by word.

## License

The Tanzil text is distributed under CC BY 3.0 (https://tanzil.net/docs/text_license). Keep the
attribution when redistributing.

## Known data quirks

- The `quran_sharif` package text starts the first verse of surahs 2–114 (except 9) with the
  basmala. `HifzLexicon` drops it.
- Verse 37:130 has a different word split. It falls back to the Mushaf letters (looser match, no
  word recording).

## Word audio

- Word N of a verse: `https://audio.qurancdn.com/wbw/SSS_AAA_NNN.mp3` (surah, ayah, word, each
  zero-padded to 3 digits).
- Downloaded on first use and cached under Application Support.
- If a word clip is unavailable, the verse recording is played instead (`RecitationStore`). If that
  fails too, the cubit reports `HifzProblem.audioUnavailable`.
