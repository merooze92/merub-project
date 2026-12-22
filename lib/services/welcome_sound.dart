import 'package:audioplayers/audioplayers.dart';

class WelcomeSound {
  final _player = AudioPlayer();
  Future<void> play() => _player.play(AssetSource('hapoo.wav'), volume: .55);
  Future<void> stop() => _player.stop();
  Future<void> dispose() => _player.dispose();
}
