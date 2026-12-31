import 'dart:async';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';

import '../../../core/audio/audio_library.dart';
import '../../../core/services/app_audio_player.dart';
import '../../quran/data/services/mushaf_library.dart';
import '../../quran/data/services/recitation_store.dart';
import 'hifz_lexicon.dart';

/// What was played for a word.
enum HifzClip { word, verse }

class HifzAudioUnavailable implements Exception {
  const HifzAudioUnavailable();
}

/// Plays the correct recitation of a word, or of its verse.
abstract class HifzClipPlayer {
  /// Plays the recording of [word]. Falls back to the whole verse when the
  /// word has no recording or cannot be fetched. Completes when it ends.
  Future<HifzClip> playWord(HifzWord word);

  Future<void> playVerse(int surah, int ayah);

  /// Fetches the recordings of [words] ahead of time, most urgent first, so
  /// that playing them starts at once. Failures are silent.
  void prepare(Iterable<HifzWord> words);

  Future<void> stop();

  Future<void> dispose();
}

/// [HifzClipPlayer] with its own player, apart from the recitation service so
/// it never touches the lock-screen controls.
class HifzAudio implements HifzClipPlayer {
  HifzAudio({AudioPlayer? player, http.Client? client, Directory? cache})
    : _player = player ?? AppAudioPlayer(),
      _client = client ?? http.Client(),
      _cache = cache;

  final AudioPlayer _player;

  /// Kept open so that only the first word pays for a new connection.
  final http.Client _client;
  Directory? _cache;
  final _fetching = <String, Future<File>>{};
  Future<void> _preparing = Future.value();

  Future<Directory> _folder() async {
    final existing = _cache;
    if (existing != null) return existing;
    final support = await getApplicationSupportDirectory();
    final folder = Directory('${support.path}/hifz_words');
    await folder.create(recursive: true);
    return _cache = folder;
  }

  /// The recording of [word] on disk, fetched the first time and kept, so the
  /// next play works offline. Two callers share one download.
  Future<File> wordFile(HifzWord word) =>
      _fetching[word.key] ??= _fetch(word).whenComplete(() {
        _fetching.remove(word.key);
      });

  Future<File> _fetch(HifzWord word) async {
    final file = File(
      '${(await _folder()).path}/${word.surah}_${word.ayah}_${word.number}.mp3',
    );
    if (await file.exists() && await file.length() > 0) return file;
    final uri = word.audioUri;
    if (uri.scheme != 'https' || uri.host != 'audio.qurancdn.com') {
      throw const HifzAudioUnavailable();
    }
    final response = await _client.get(uri).timeout(const Duration(seconds: 8));
    if (response.statusCode != 200 || response.bodyBytes.isEmpty) {
      throw const HifzAudioUnavailable();
    }
    final draft = File('${file.path}.part');
    await draft.writeAsBytes(response.bodyBytes, flush: true);
    return draft.rename(file.path);
  }

  @override
  void prepare(Iterable<HifzWord> words) {
    // One after another: a clip is 40-80 KB, and the reciter may be on mobile
    // data and about to need the connection for speech recognition.
    for (final word in words.where((word) => word.hasWordAudio)) {
      _preparing = _preparing
          .then((_) => wordFile(word))
          .then((_) {})
          .onError((_, _) {});
    }
  }

  @override
  Future<HifzClip> playWord(HifzWord word) async {
    if (word.hasWordAudio) {
      try {
        final file = await wordFile(word);
        await _player
            .setFilePath(file.path)
            .timeout(const Duration(seconds: 6));
        await _play();
        return HifzClip.word;
      } catch (_) {
        await _player.stop();
      }
    }
    await playVerse(word.surah, word.ayah);
    return HifzClip.verse;
  }

  @override
  Future<void> playVerse(int surah, int ayah) async {
    try {
      final verse = MushafLibrary.surah(surah).ayahs[ayah - 1];
      final store = await RecitationStore.open(await selectedReciter());
      final saved = await store.savedFileFor(verse);
      await (saved != null
              ? _player.setFilePath(saved.path)
              : _player.setUrl(store.uriFor(verse).toString()))
          .timeout(const Duration(seconds: 8));
      await _play();
    } catch (_) {
      await _player.stop();
      throw const HifzAudioUnavailable();
    }
  }

  Future<void> _play() async {
    await _player.seek(Duration.zero);
    await _player.play();
  }

  @override
  Future<void> stop() => _player.stop();

  @override
  Future<void> dispose() {
    _client.close();
    return _player.dispose();
  }
}
