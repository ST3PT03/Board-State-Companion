import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'sound_player_stub.dart'
    if (dart.library.js_interop) 'sound_player_web.dart';

/// Tabletop sound effect cues triggered by board actions.
enum BoardSound {
  treasureCreated,
  artifactSacrificed,
  tokenCreated,
  counterAdded,
  tapChanged,
  tokenRemoved,
}

final soundEffectServiceProvider = Provider<SoundEffectService>((ref) {
  return SoundEffectService();
});

/// Synthesizes lightweight, zero-asset 16-bit PCM WAV tabletop sound effects
/// (coin chimes for Treasures, crack shimmer for sacrifice, buff arpeggio, card tap).
class SoundEffectService {
  SoundEffectService({this.enabledInRuntime = true});

  final bool enabledInRuntime;
  final Map<BoardSound, String> _cachedDataUris = {};

  void play(BoardSound sound) {
    if (!enabledInRuntime) return;
    final uri = _cachedDataUris.putIfAbsent(sound, () => _buildDataUri(sound));
    playWavDataUri(uri);
  }

  String _buildDataUri(BoardSound sound) {
    final samples = switch (sound) {
      // Bright metallic two-note gold coin clink (B5 -> E6 with bell overtone):
      BoardSound.treasureCreated => _synthesizeSequence([
          const _ToneNote(freqHz: 987.77, durationMs: 75, overtoneRatio: 2.76),
          const _ToneNote(freqHz: 1318.51, durationMs: 170, overtoneRatio: 2.76),
        ]),
      // Crisp coin-spend / artifact crack shimmer (E6 -> B5 -> G#5):
      BoardSound.artifactSacrificed => _synthesizeSequence([
          const _ToneNote(freqHz: 1318.51, durationMs: 55, overtoneRatio: 2.4),
          const _ToneNote(freqHz: 987.77, durationMs: 65, overtoneRatio: 2.1),
          const _ToneNote(freqHz: 830.61, durationMs: 120, overtoneRatio: 1.8),
        ]),
      // Warm creature summon fifth (C5 -> G5):
      BoardSound.tokenCreated => _synthesizeSequence([
          const _ToneNote(freqHz: 523.25, durationMs: 70, overtoneRatio: 1.5),
          const _ToneNote(freqHz: 783.99, durationMs: 115, overtoneRatio: 2.0),
        ]),
      // Ascending +1/+1 buff chime (D5 -> F#5 -> A5):
      BoardSound.counterAdded => _synthesizeSequence([
          const _ToneNote(freqHz: 587.33, durationMs: 55, overtoneRatio: 2.0),
          const _ToneNote(freqHz: 739.99, durationMs: 55, overtoneRatio: 2.0),
          const _ToneNote(freqHz: 880.00, durationMs: 105, overtoneRatio: 2.0),
        ]),
      // Subtle crisp card-tap tick:
      BoardSound.tapChanged => _synthesizeSequence([
          const _ToneNote(freqHz: 290.0, durationMs: 42, overtoneRatio: 1.5),
        ]),
      // Soft low token-removal thud:
      BoardSound.tokenRemoved => _synthesizeSequence([
          const _ToneNote(freqHz: 220.0, durationMs: 55, overtoneRatio: 1.2),
          const _ToneNote(freqHz: 155.56, durationMs: 80, overtoneRatio: 1.2),
        ]),
    };

    final wavBytes = _encodePcm16MonoWav(samples, sampleRate: 22050);
    return 'data:audio/wav;base64,${base64Encode(wavBytes)}';
  }

  Int16List _synthesizeSequence(List<_ToneNote> notes) {
    const sampleRate = 22050;
    final totalSamples = notes.fold<int>(
      0,
      (sum, n) => sum + ((n.durationMs * sampleRate) ~/ 1000),
    );
    final buffer = Int16List(totalSamples);
    var offset = 0;

    for (final note in notes) {
      final count = (note.durationMs * sampleRate) ~/ 1000;
      for (var i = 0; i < count; i++) {
        final t = i / sampleRate;
        // Fast attack (4ms) + exponential decay for crisp percussive chime feel:
        final attack = (i / (0.004 * sampleRate)).clamp(0.0, 1.0);
        final decay = math.exp(-4.8 * (i / count));
        final env = attack * decay;

        final fundamental = math.sin(2 * math.pi * note.freqHz * t);
        final overtone =
            0.35 * math.sin(2 * math.pi * note.freqHz * note.overtoneRatio * t);
        final sample = ((fundamental + overtone) * 0.65 * env * 32767)
            .round()
            .clamp(-32768, 32767);
        buffer[offset + i] = sample;
      }
      offset += count;
    }

    return buffer;
  }

  Uint8List _encodePcm16MonoWav(Int16List samples, {required int sampleRate}) {
    final dataByteLength = samples.length * 2;
    final byteData = ByteData(44 + dataByteLength);

    void writeAscii(int offset, String text) {
      for (var i = 0; i < text.length; i++) {
        byteData.setUint8(offset + i, text.codeUnitAt(i));
      }
    }

    writeAscii(0, 'RIFF');
    byteData.setUint32(4, 36 + dataByteLength, Endian.little);
    writeAscii(8, 'WAVE');
    writeAscii(12, 'fmt ');
    byteData.setUint32(16, 16, Endian.little); // PCM header size
    byteData.setUint16(20, 1, Endian.little); // PCM = 1
    byteData.setUint16(22, 1, Endian.little); // Mono = 1 channel
    byteData.setUint32(24, sampleRate, Endian.little);
    byteData.setUint32(28, sampleRate * 2, Endian.little); // Byte rate
    byteData.setUint16(32, 2, Endian.little); // Block align
    byteData.setUint16(34, 16, Endian.little); // 16 bits per sample
    writeAscii(36, 'data');
    byteData.setUint32(40, dataByteLength, Endian.little);

    for (var i = 0; i < samples.length; i++) {
      byteData.setInt16(44 + i * 2, samples[i], Endian.little);
    }

    return byteData.buffer.asUint8List();
  }
}

class _ToneNote {
  const _ToneNote({
    required this.freqHz,
    required this.durationMs,
    required this.overtoneRatio,
  });

  final double freqHz;
  final int durationMs;
  final double overtoneRatio;
}
