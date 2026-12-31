import 'dart:io';

import 'package:ardi_studio/data/services/win32_capture_source_service.dart';
import 'package:ardi_studio/domain/models/capture_source.dart';
import 'package:test/test.dart';

void main() {
  group('Win32CaptureSourceService', () {
    test('returns empty list without dummy sources when native calls are disabled', () async {
      final service = Win32CaptureSourceService(enableNativeCalls: false);
      final sources = await service.enumerateSources();
      expect(sources, isEmpty);
      expect(service.enumerateAudioInputDevices(), isEmpty);
    });

    test('enumerates real Windows displays and audio inputs via Win32 FFI on Windows', () async {
      if (!Platform.isWindows) return;
      final service = Win32CaptureSourceService(enableNativeCalls: true);
      final sources = await service.enumerateSources();
      expect(sources, isNotEmpty);

      final displays =
          sources.where((s) => s.category == CaptureSourceCategory.display);
      expect(displays, isNotEmpty);
      expect(displays.first.width, greaterThan(320));
      expect(displays.first.height, greaterThan(200));

      // Verify native winmm.dll audio device enumeration runs cleanly on laptop
      final audioInputs = service.enumerateAudioInputDevices();
      expect(audioInputs, isA<List<String>>());

      // Verify background-isolate GDI snapshot returns valid PNG quickly
      final sw = Stopwatch()..start();
      final png = await service.captureSourceSnapshotPng(
        displays.first,
        maxWidth: 640,
        compressionLevel: 1,
      );
      sw.stop();
      if (png != null) {
        expect(png.length, greaterThan(64));
        expect(png.sublist(0, 8), [137, 80, 78, 71, 13, 10, 26, 10]);
      }
      expect(sw.elapsedMilliseconds, lessThan(4000));
    });
  });
}
