import 'dart:js_interop';
import 'package:web/web.dart';

// Native play() rejects immediately on autoplay denial. A suspended Web Audio
// context can otherwise wait for an unrelated click and play during navigation.
class WelcomeSound {
  final _audio = HTMLAudioElement()
    ..src = 'assets/assets/hapoo.wav'
    ..volume = .55;
  Future<void> play() async {
    await _audio.play().toDart;
  }

  Future<void> stop() async {
    _audio.pause();
  }

  Future<void> dispose() => stop();
}
