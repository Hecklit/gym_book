import 'dart:math' as math;
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class SoundService {
  static final SoundService _instance = SoundService._internal();
  factory SoundService() => _instance;
  SoundService._internal();

  AudioPlayer? _player;
  Uint8List? _beepBytes;

  Future<void> init() async {
    try {
      _player = AudioPlayer();
      _beepBytes = generateTimerBeepWav();
    } catch (e) {
      debugPrint('SoundService init error: $e');
    }
  }

  Future<void> playTimerEndBeep() async {
    try {
      // 1. Trigger haptic vibration
      HapticFeedback.heavyImpact();

      // 2. Play synthesized triple-beep tone via AudioPlayer
      _player ??= AudioPlayer();
      _beepBytes ??= generateTimerBeepWav();

      await _player?.play(BytesSource(_beepBytes!));
    } catch (e) {
      debugPrint('Error playing sound with AudioPlayer: ');
      // Fallback to SystemSound alert
      try {
        await SystemSound.play(SystemSoundType.alert);
      } catch (_) {}
    }
  }

  /// Generates a clean 3-pulse gym timer beep in PCM WAV format (mono, 44.1kHz, 16-bit).
  static Uint8List generateTimerBeepWav() {
    const sampleRate = 44100;
    const numChannels = 1;
    const bitsPerSample = 16;

    // Pattern: 3 beeps (1000Hz, 1000Hz, 1400Hz)
    final pulses = [
      (freq: 1000.0, durationMs: 120),
      (freq: 0.0, durationMs: 60), // silence
      (freq: 1000.0, durationMs: 120),
      (freq: 0.0, durationMs: 60), // silence
      (freq: 1400.0, durationMs: 250), // high pitch finish beep
    ];

    final totalSamples = pulses.fold<int>(0, (sum, p) => sum + (sampleRate * p.durationMs ~/ 1000));
    final dataSize = totalSamples * numChannels * (bitsPerSample ~/ 8);
    final buffer = ByteData(44 + dataSize);

    // RIFF header
    buffer.setUint8(0, 0x52); // 'R'
    buffer.setUint8(1, 0x49); // 'I'
    buffer.setUint8(2, 0x46); // 'F'
    buffer.setUint8(3, 0x46); // 'F'
    buffer.setUint32(4, 36 + dataSize, Endian.little);
    buffer.setUint8(8, 0x57);  // 'W'
    buffer.setUint8(9, 0x41);  // 'A'
    buffer.setUint8(10, 0x56); // 'V'
    buffer.setUint8(11, 0x45); // 'E'

    // fmt chunk
    buffer.setUint8(12, 0x66); // 'f'
    buffer.setUint8(13, 0x6D); // 'm'
    buffer.setUint8(14, 0x74); // 't'
    buffer.setUint8(15, 0x20); // ' '
    buffer.setUint32(16, 16, Endian.little); // chunk size 16
    buffer.setUint16(20, 1, Endian.little); // PCM format
    buffer.setUint16(22, numChannels, Endian.little);
    buffer.setUint32(24, sampleRate, Endian.little);
    buffer.setUint32(28, sampleRate * numChannels * (bitsPerSample ~/ 8), Endian.little); // Byte rate
    buffer.setUint16(32, numChannels * (bitsPerSample ~/ 8), Endian.little); // Block align
    buffer.setUint16(34, bitsPerSample, Endian.little);

    // data chunk
    buffer.setUint8(36, 0x64); // 'd'
    buffer.setUint8(37, 0x61); // 'a'
    buffer.setUint8(38, 0x74); // 't'
    buffer.setUint8(39, 0x61); // 'a'
    buffer.setUint32(40, dataSize, Endian.little);

    int offset = 44;
    for (final pulse in pulses) {
      final pulseSamples = sampleRate * pulse.durationMs ~/ 1000;
      final freq = pulse.freq;

      for (int i = 0; i < pulseSamples; i++) {
        int sampleVal = 0;
        if (freq > 0) {
          // Apply gentle envelope (fade in/out 5ms) to prevent speaker clicks
          final t = i / sampleRate;
          double envelope = 1.0;
          const rampSamples = sampleRate * 5 ~/ 1000; // 5ms ramp
          if (i < rampSamples) {
            envelope = i / rampSamples;
          } else if (i > pulseSamples - rampSamples) {
            envelope = (pulseSamples - i) / rampSamples;
          }

          final rawSin = math.sin(2 * math.pi * freq * t);
          sampleVal = (rawSin * 30000.0 * envelope).toInt().clamp(-32768, 32767);
        }
        buffer.setInt16(offset, sampleVal, Endian.little);
        offset += 2;
      }
    }

    return buffer.buffer.asUint8List();
  }

  void dispose() {
    _player?.dispose();
  }
}
