#!/usr/bin/env python3
"""Builds the religious texts bundled with the app from their publishers.

    python3 tool/build_sacred_texts.py

Writes assets/data/hadith.json and assets/data/quran_notes/*.json.gz. Texts are
copied unchanged: HadeethEnc.com and QuranEnc.com allow republishing with
attribution, the version number and no modification, so never edit the output
by hand. Run this again to pick up a newer version.

The adhkar in assets/data/adhkar/ are edited by hand: each one names the
narrations it is taken from, which this script then bundles, and
test/adhkar_test.dart checks its words against them.
"""

import concurrent.futures as futures
import datetime
import gzip
import json
import pathlib
import unicodedata
import urllib.error
import urllib.request

ROOT = pathlib.Path(__file__).resolve().parent.parent
DATA = ROOT / 'assets' / 'data'
HADEETH = 'https://hadeethenc.com/api/v1/hadeeths/one/?language={}&id={}'
QURAN = 'https://quranenc.com/api/v1/translation/sura/{}/{}'
BOOKS = 'https://cdn.jsdelivr.net/gh/fawazahmed0/hadith-api@1/editions/{}/{}.json'

# HadeethEnc ids. What each one is used for lives in the Dart code.
HADITH = """
6259 10948 5516 3567 4809 65928 65087 5477 4716 5507 5475 4201 4558 3575 4177
3441 4566 65734 11286 3365 3574 3591 10950 5435 4198 4968 65424 65715 66400
65088 5436 11306 5479 65721 5845 10411 4560 6461
4196 3546 3738 65491 10107 6271 4438 4498 4457 65512 4202 3755 4540 4944 6179
65602 4520 4454 4525 66270 65523 4495 6185 65240 6177 65511 65504 2753 6105
65508 10110 65497 65498 65492 4439 3449
5502 5482 5485 5487 5488 3142 3057 3596 5329 5503 3518 2932 10410 5878 6040
65461 5100 3232 5914 6072 65921 5915
6275 10851 5913 10113 5907 65054 6274 6258
10121 65874 6183 65517 11261 6255 65519
""".split()

# Narrations HadeethEnc does not carry: (key, edition, number, first words of
# the text after the chain of narrators, last words to keep, source and grade
# in Arabic and in English). The grades are Al-Albani's.
BOOK_HADITH = [
    ('ibnmajah-3850', 'ibnmajah', 3850, 'يا رسول الله', None,
     'رواه ابن ماجه (3850)', 'صحيح', 'Sunan Ibn Majah 3850', 'Sahih'),
    ('ibnmajah-925', 'ibnmajah', 925, 'عن أم سلمة', None,
     'رواه ابن ماجه (925)', 'صحيح', 'Sunan Ibn Majah 925', 'Sahih'),
    ('ibnmajah-3868', 'ibnmajah', 3868, 'عن أبي هريرة', None,
     'رواه ابن ماجه (3868)', 'صحيح', 'Sunan Ibn Majah 3868', 'Sahih'),
    ('muslim-2692', 'muslim', 6843, 'عن أبي هريرة', None,
     'رواه مسلم', 'صحيح', 'Sahih Muslim', 'Sahih'),
    ('muslim-1134', 'muslim', 2666, 'سمعت عبد الله', None,
     'رواه مسلم', 'صحيح', 'Sahih Muslim', 'Sahih'),
    ('muslim-1138', 'muslim', 2672, 'عن أبي هريرة', None,
     'رواه مسلم', 'صحيح', 'Sahih Muslim', 'Sahih'),
    ('tirmidhi-761', 'tirmidhi', 761, 'يا أبا ذر', 'وخمس عشرة',
     'رواه الترمذي (761)', 'حسن صحيح', 'Jami` at-Tirmidhi 761', 'Hasan Sahih'),
    ('muslim-234', 'muslim', 553, 'ما منكم من أحد', None,
     'رواه مسلم', 'صحيح', 'Sahih Muslim', 'Sahih'),
    ('bukhari-5010', 'bukhari', 5010, 'عن أبي هريرة', None,
     'رواه البخاري (5010)', 'صحيح', 'Sahih al-Bukhari 5010', 'Sahih'),
    ('bukhari-6311', 'bukhari', 6311, 'البراء بن عازب', None,
     'رواه البخاري (6311)', 'صحيح', 'Sahih al-Bukhari 6311', 'Sahih'),
    ('bukhari-6363', 'bukhari', 6363, 'فكنت أسمعه', 'وغلبة الرجال',
     'رواه البخاري (6363)', 'صحيح', 'Sahih al-Bukhari 6363', 'Sahih'),
    ('bukhari-6384', 'bukhari', 6384, 'يا عبد الله بن قيس', None,
     'رواه البخاري (6384)', 'صحيح', 'Sahih al-Bukhari 6384', 'Sahih'),
    ('bukhari-6388', 'bukhari', 6388, 'عن ابن عباس', None,
     'رواه البخاري (6388)', 'صحيح', 'Sahih al-Bukhari 6388', 'Sahih'),
    ('abudawud-871', 'abudawud', 871, 'عن حذيفة', None,
     'رواه أبو داود (871)', 'صحيح', 'Sunan Abi Dawud 871', 'Sahih'),
    ('abudawud-1425', 'abudawud', 1425, 'قال الحسن بن علي', None,
     'رواه أبو داود (1425)', 'صحيح', 'Sunan Abi Dawud 1425', 'Sahih'),
    ('abudawud-1573', 'abudawud', 1573, 'فإذا كانت لك', 'نصف دينار',
     'رواه أبو داود (1573)', 'صحيح', 'Sunan Abi Dawud 1573', 'Sahih'),
    ('abudawud-3767', 'abudawud', 3767, 'عن عائشة', None,
     'رواه أبو داود (3767)', 'صحيح', 'Sunan Abi Dawud 3767', 'Sahih'),
    ('abudawud-4020', 'abudawud', 4020, 'عن أبي سعيد', 'وشر ما صنع له',
     'رواه أبو داود (4020)', 'صحيح', 'Sunan Abi Dawud 4020', 'Sahih'),
    ('abudawud-5045', 'abudawud', 5045, 'عن حفصة', None,
     'رواه أبو داود (5045)', 'صحيح دون قوله ثلاث مرار',
     'Sunan Abi Dawud 5045', 'Sahih, except for “three times”'),
    ('abudawud-5090', 'abudawud', 5090, 'حدثني عبد الرحمن بن أبي بكرة', None,
     'رواه أبو داود (5090)', 'إسناده حسن',
     'Sunan Abi Dawud 5090', 'Hasan chain'),
    ('tirmidhi-3425', 'tirmidhi', 3425, 'عن عائشة', None,
     'رواه الترمذي (3425)', 'صحيح', 'Jami` at-Tirmidhi 3425', 'Sahih'),
    ('tirmidhi-3524', 'tirmidhi', 3524, 'عن أنس', 'برحمتك أستغيث',
     'رواه الترمذي (3524)', 'حسن', 'Jami` at-Tirmidhi 3524', 'Hasan'),
]

# Narrations found in neither, copied with their grade and page address.
GRADED = ROOT / 'tool' / 'graded_narrations.json'

NOTES = {
    'muyassar': ('arabic_moyassar', '1.0.1', 'التفسير الميسر',
                 'At-Tafsir Al-Muyassar'),
    'saheeh': ('english_saheeh', '1.1.2', 'ترجمة المعاني (نور إنترناشونال)',
               'English translation, Noor International Center'),
}


def fetch(url, required=True):
    request = urllib.request.Request(url, headers={'User-Agent': 'sacred-texts-builder/1.0'})
    for attempt in range(4):
        try:
            with urllib.request.urlopen(request, timeout=40) as response:
                return json.load(response)
        except urllib.error.HTTPError as error:
            if error.code == 404 and not required:
                return None
        except OSError:
            pass
    if required:
        raise SystemExit(f'Could not fetch {url}')
    return None


def hadith(key):
    entry = {}
    for language in ('ar', 'en'):
        data = fetch(HADEETH.format(language, key), required=language == 'ar')
        if data and data.get('hadeeth'):
            entry[language] = {
                'title': data['title'].strip(),
                'text': data['hadeeth'].strip(),
                'source': (data.get('attribution') or '').strip(),
                'grade': (data.get('grade') or '').strip(),
            }
    return key, entry


def between(text, start, end):
    """The words from [start] to [end], matched without vowel marks."""
    text = unicodedata.normalize('NFC', text)
    letters = [i for i, char in enumerate(text) if not unicodedata.combining(char)]
    bare = ''.join(text[i] for i in letters)
    first = bare.index(start)
    if end is None:
        return text[letters[first]:].strip()
    after = bare.index(end, first) + len(end)
    return text[letters[first]:letters[after] if after < len(letters) else None].strip()


def clean(text):
    """Drops the quote and direction marks the edition ends its texts with."""
    return ' '.join(text.replace('\u200f', '').replace('"', '').split()).strip(' .-')


def book_hadith(item):
    key, book, number, start, end, source_ar, grade_ar, source_en, grade_en = item
    arabic = fetch(BOOKS.format(f'ara-{book}', number))['hadiths'][0]['text']
    # The edition's English is not included: its licence covers the collection,
    # and the translators are not named.
    return key, {
        'origin': 'github.com/fawazahmed0/hadith-api',
        'ar': {'text': clean(between(arabic, start, end)),
               'source': source_ar, 'grade': grade_ar},
        'en': {'source': source_en, 'grade': grade_en},
    }


def adhkar_ids():
    """The HadeethEnc narrations the adhkar are taken from."""
    return [
        key
        for path in sorted((DATA / 'adhkar').glob('*.json'))
        for item in json.loads(path.read_text())
        for key in item.get('hadith', [])
        if key.isdigit()
    ]


def notes(name):
    key, version, title_ar, title_en = NOTES[name]
    with futures.ThreadPoolExecutor(6) as pool:
        suras = list(pool.map(
            lambda sura: fetch(QURAN.format(key, sura))['result'],
            range(1, 115)))
    texts = [[ayah['translation'].strip() for ayah in sura] for sura in suras]
    total = sum(map(len, texts))
    if total != 6236 or not all(text for sura in texts for text in sura):
        raise SystemExit(f'{key}: expected 6236 texts, got {total}')
    folder = DATA / 'quran_notes'
    folder.mkdir(exist_ok=True)
    footnotes = {
        f"{ayah['sura']}:{ayah['aya']}": ayah['footnotes'].strip()
        for sura in suras for ayah in sura if (ayah.get('footnotes') or '').strip()
    }
    body = json.dumps({
        'version': version, 'titleAr': title_ar, 'titleEn': title_en,
        'source': 'QuranEnc.com', 'suras': texts, 'footnotes': footnotes,
    }, ensure_ascii=False, separators=(',', ':')).encode()
    path = folder / f'{name}.json.gz'
    path.write_bytes(gzip.compress(body, 9, mtime=0))
    print(f'{path.relative_to(ROOT)}: {total} ayahs, {path.stat().st_size} bytes')


def main():
    with futures.ThreadPoolExecutor(12) as pool:
        items = dict(pool.map(hadith, dict.fromkeys(HADITH + adhkar_ids())))
    items.update(map(book_hadith, BOOK_HADITH))
    items.update(json.loads(GRADED.read_text()))
    path = DATA / 'hadith.json'
    path.write_text(json.dumps({
        'version': datetime.date.today().isoformat(),
        'source': 'HadeethEnc.com',
        'hadith': items,
    }, ensure_ascii=False, indent=1) + '\n')
    print(f'{path.relative_to(ROOT)}: {len(items)} narrations, '
          f'{sum("en" not in item for item in items.values())} without English')
    for name in NOTES:
        notes(name)


if __name__ == '__main__':
    main()
