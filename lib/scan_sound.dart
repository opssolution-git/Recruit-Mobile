import 'package:audioplayers/audioplayers.dart';

/// The short sound of a successful scan. Kept outside the scan page, which closes while it plays.
/// Quiet when the phone is on silent, and it does not stop the person's music.
class ScanSound {
  static Future<AudioPlayer>? _ready;

  static Future<AudioPlayer> _load() async {
    final player = AudioPlayer();
    await player.setAudioContext(
      AudioContext(
        android: const AudioContextAndroid(
          contentType: AndroidContentType.sonification,
          usageType: AndroidUsageType.notificationRingtone,
          audioFocus: AndroidAudioFocus.none,
        ),
        iOS: AudioContextIOS(category: AVAudioSessionCategory.ambient, options: const {}),
      ),
    );
    await player.setPlayerMode(PlayerMode.lowLatency);
    await player.setReleaseMode(ReleaseMode.stop);
    await player.setSource(AssetSource('sounds/scan.wav'));
    return player;
  }

  /// Loads the sound early, so it plays at once. Scanning works the same without it.
  static Future<void> prepare() async {
    try {
      await (_ready ??= _load());
    } catch (_) {
      _ready = null;
    }
  }

  static Future<void> play() async {
    try {
      final player = await (_ready ??= _load());
      await player.stop();
      await player.resume();
    } catch (_) {
      _ready = null;
    }
  }
}
