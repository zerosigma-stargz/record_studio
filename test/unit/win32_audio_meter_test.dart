import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:ardi_studio/data/services/win32_audio_meter_service.dart';
import 'package:test/test.dart';

void main() {
  group('Win32AudioMeterService', () {
    test('analyzes silence and sine wave PCM16 samples accurately', () {
      final silence = Int16List(800);
      final silentStats = Win32AudioMeterService.analyzePcm16(silence);
      expect(silentStats.db, -60);
      expect(silentStats.level, 0.0);

      // Generate a -12 dB 440 Hz tone
      final tone = Int16List(800);
      for (var i = 0; i < tone.length; i++) {
        tone[i] = (math.sin(2 * math.pi * 440 * i / 16000) * 8000).round();
      }
      final toneStats = Win32AudioMeterService.analyzePcm16(tone);
      expect(toneStats.db, greaterThan(-24));
      expect(toneStats.level, greaterThan(0.5));
      expect(toneStats.bands, hasLength(6));
      expect(toneStats.bands.any((b) => b > 0.3), isTrue);
    });

    test('matches truncated winmm device names against full DirectShow names', () {
      const devices = [
        (id: 0, name: 'Microphone (Realtek(R) Audio)'),
        (id: 1, name: 'Stereo Mix (Realtek(R) Audio)'),
        (id: 2, name: 'Microphone Array (Realtek(R) Au'),
      ];
      expect(
        Win32AudioMeterService.matchWaveInDeviceId(
          'Microphone (Realtek(R) Audio)',
          devices,
        ),
        0,
      );
      expect(
        Win32AudioMeterService.matchWaveInDeviceId(
          'Stereo Mix (Realtek(R) Audio)',
          devices,
        ),
        1,
      );
      expect(
        Win32AudioMeterService.matchWaveInDeviceId(
          'Microphone Array (Realtek(R) Audio)',
          devices,
        ),
        2,
      );
    });

    test('starts and stops live winmm audio meter cleanly on Windows', () async {
      if (!Platform.isWindows) return;
      final meter = Win32AudioMeterService(enableNativeMeter: true);
      await meter.start();
      await Future<void>.delayed(const Duration(milliseconds: 300));
      final latest = meter.latest;
      expect(latest.micLevel, inInclusiveRange(0.0, 1.0));
      expect(latest.micDb, inInclusiveRange(-60, 0));
      expect(latest.micBands, hasLength(6));
      await meter.dispose();
    });
  });
}
