import 'package:audio_session/audio_session.dart';
import 'package:just_audio/just_audio.dart';

/// An [AudioPlayer] for sound the user asked for.
///
/// just_audio stays silent when Android refuses audio focus. Some phones refuse
/// it to every app for days, after a call the system never marked as ended, so
/// the first tap on play did nothing. This player asks for focus, so other apps
/// still pause, but plays whatever the answer is.
class AppAudioPlayer extends AudioPlayer {
  AppAudioPlayer() : super(handleAudioSessionActivation: false);

  int _request = 0;

  @override
  Future<void> play() async {
    if (playing) return;
    final request = ++_request;
    final session = await AudioSession.instance;
    await session.setActive(true);
    // Paused or stopped while waiting for the answer.
    if (request == _request) await super.play();
  }

  @override
  Future<void> pause() {
    _request++;
    return super.pause();
  }

  @override
  Future<void> stop() {
    _request++;
    return super.stop();
  }
}
