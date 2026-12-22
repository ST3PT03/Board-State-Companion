import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

const _audioChannel =
    MethodChannel('com.jsboardstatebuilders.board_state_companion/audio');

/// Native mobile player using low-latency AudioTrack via MethodChannel.
void playWavDataUri(String dataUri) {
  try {
    if (dataUri.startsWith('data:audio/wav;base64,')) {
      final base64Str = dataUri.substring('data:audio/wav;base64,'.length);
      final wavBytes = base64Decode(base64Str);
      // Standard WAV header is 44 bytes; remaining bytes are raw 16-bit PCM:
      if (wavBytes.length > 44) {
        final pcmBytes = Uint8List.sublistView(wavBytes, 44);
        _audioChannel.invokeMethod<void>('playPcm', {
          'bytes': pcmBytes,
          'sampleRate': 22050,
        }).catchError((dynamic e) {
          debugPrint('AudioTrack playback warning: $e');
          SystemSound.play(SystemSoundType.click);
        });
        HapticFeedback.selectionClick();
        return;
      }
    }
  } catch (e) {
    debugPrint('Native audio error: $e');
  }

  // Fallback if decoding fails:
  SystemSound.play(SystemSoundType.click);
  HapticFeedback.selectionClick();
}
