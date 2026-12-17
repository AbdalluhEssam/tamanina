"""Build assets/data/hifz_words.txt, the standard-spelling form of every word.

Speech recognition returns modern Arabic spelling ("الصلاة", "صراط") while the
Mushaf text uses the Uthmani spelling ("ٱلصَّلَوٰةَ", "صِرَٰطَ"). The recitation
checker compares what it hears with this file instead of the Uthmani letters.

Source: Quran.com API v4, `text_imlaei` (Tanzil simple text), word by word. The
Tanzil text is distributed under CC BY 3.0 (https://tanzil.net/docs/text_license);
keep the attribution when redistributing.

Output, one line per verse, UTF-8, vowel marks removed. Mushaf words are
separated by `|`, and one Mushaf word may hold several modern words ("يا أيها"),
separated by a space:

    <surah>:<ayah>\t<word>|<word>| ...

The audio of word N of a verse is always
`https://audio.qurancdn.com/wbw/SSS_AAA_NNN.mp3`.

Usage (from the repo root):

    python3 tool/build_hifz_words.py [cache_dir]

`cache_dir` keeps the raw API pages so a rerun does not hit the network again.
"""
import json
import os
import re
import sys
import time
import urllib.request

API = ('https://api.quran.com/api/v4/verses/by_chapter/{chapter}'
       '?words=true&word_fields=text_imlaei&per_page=50&page={page}')
MARKS = re.compile('[ؐ-ًؚ-ٰٟۖ-ۭـ]')


def fetch(chapter, page, cache):
    path = os.path.join(cache, f'{chapter}_{page}.json')
    if os.path.exists(path):
        return json.load(open(path, encoding='utf-8'))
    for attempt in range(5):
        try:
            request = urllib.request.Request(
                API.format(chapter=chapter, page=page),
                headers={'User-Agent': 'hifz-words-builder/1.0',
                         'Accept': 'application/json'})
            with urllib.request.urlopen(request, timeout=30) as r:
                data = json.load(r)
            json.dump(data, open(path, 'w', encoding='utf-8'),
                      ensure_ascii=False)
            time.sleep(0.15)
            return data
        except Exception as error:  # noqa: BLE001 - retry any network error
            print('retry', chapter, page, error, file=sys.stderr)
            time.sleep(1 + attempt * 2)
    raise SystemExit(f'giving up on chapter {chapter} page {page}')


def main():
    cache = sys.argv[1] if len(sys.argv) > 1 else 'hifz_cache'
    os.makedirs(cache, exist_ok=True)
    lines = []
    for chapter in range(1, 115):
        page = 1
        while page:
            data = fetch(chapter, page, cache)
            for verse in data['verses']:
                words = []
                for w in verse['words']:
                    if w['char_type_name'] != 'word':
                        continue
                    # A pause sign can ride along after a space; drop it.
                    # One Mushaf word can be two modern words ("يا أيها").
                    parts = MARKS.sub('', w['text_imlaei']).split()
                    assert parts, (verse['verse_key'], w)
                    words.append(' '.join(parts))
                lines.append(f"{verse['verse_key']}\t{'|'.join(words)}")
            page = data['pagination']['next_page']
    out = os.path.join(os.path.dirname(__file__), '..', 'assets', 'data',
                       'hifz_words.txt')
    with open(out, 'w', encoding='utf-8') as f:
        f.write('\n'.join(lines) + '\n')
    print(len(lines), 'verses')


if __name__ == '__main__':
    main()
