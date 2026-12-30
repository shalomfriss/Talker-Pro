import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';

/// Available tile sound effects.
const kSfxSounds = <String>['chime', 'pop', 'click', 'ping', 'soft'];

const kSfxLabels = <String, String>{
  'chime': 'Chime',
  'pop': 'Pop',
  'click': 'Click',
  'ping': 'Ping',
  'soft': 'Soft',
};

/// Plays a short sound effect when a tile is tapped.
/// Tones are generated programmatically from sine waves so no bundled audio
/// files are needed.
class SfxService {
  SfxService() {
    _player.setReleaseMode(ReleaseMode.stop);
  }

  final AudioPlayer _player = AudioPlayer();
  final Map<String, Uint8List> _cache = {};

  Future<void> play(String sound) async {
    final bytes = _cache.putIfAbsent(sound, () => _generate(sound));
    await _player.play(BytesSource(bytes));
  }

  void dispose() => _player.dispose();

  // ---------------------------------------------------------------------------

  Uint8List _generate(String sound) => switch (sound) {
        'pop' => _tone(frequency: 440, duration: 0.1, decayK: 20),
        'click' => _tone(frequency: 1200, duration: 0.05, decayK: 40),
        'ping' => _tone(frequency: 1046, duration: 0.55, decayK: 2.5),
        'soft' => _tone(frequency: 660, duration: 0.28, decayK: 7),
        _ => _tone(frequency: 880, duration: 0.35, decayK: 5), // chime
      };

  /// Generates a mono PCM WAV with an exponential-decay sine wave.
  /// [decayK] controls how fast the volume falls: higher = faster.
  static Uint8List _tone({
    required double frequency,
    required double duration,
    required double decayK,
    int sampleRate = 44100,
  }) {
    final numSamples = (sampleRate * duration).round();
    final dataSize = numSamples * 2; // 16-bit samples
    final totalSize = 44 + dataSize;
    final buf = ByteData(totalSize);

    // RIFF header
    buf
      ..setUint32(0, 0x52494646, Endian.big) // "RIFF"
      ..setUint32(4, totalSize - 8, Endian.little)
      ..setUint32(8, 0x57415645, Endian.big) // "WAVE"
      // fmt chunk
      ..setUint32(12, 0x666D7420, Endian.big) // "fmt "
      ..setUint32(16, 16, Endian.little)
      ..setUint16(20, 1, Endian.little) // PCM
      ..setUint16(22, 1, Endian.little) // mono
      ..setUint32(24, sampleRate, Endian.little)
      ..setUint32(28, sampleRate * 2, Endian.little) // byte rate
      ..setUint16(32, 2, Endian.little) // block align
      ..setUint16(34, 16, Endian.little) // bits per sample
      // data chunk
      ..setUint32(36, 0x64617461, Endian.big) // "data"
      ..setUint32(40, dataSize, Endian.little);

    for (int i = 0; i < numSamples; i++) {
      final t = i / sampleRate;
      final progress = i / numSamples;
      final envelope = math.exp(-progress * decayK);
      final raw = math.sin(2 * math.pi * frequency * t) * envelope * 0.7;
      final sample = (raw * 32767).round().clamp(-32768, 32767);
      buf.setInt16(44 + i * 2, sample, Endian.little);
    }

    return buf.buffer.asUint8List();
  }
}
