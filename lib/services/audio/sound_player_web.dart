import 'package:web/web.dart' as web;

/// Plays an in-memory synthesized WAV `data:audio/wav;base64,...` URI in Chrome/Web.
void playWavDataUri(String dataUri) {
  try {
    final audio = web.HTMLAudioElement()
      ..src = dataUri
      ..volume = 0.45;
    audio.play();
  } catch (_) {
    // Ignore browser autoplay restrictions if triggered without user gesture.
  }
}
