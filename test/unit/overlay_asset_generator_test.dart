import 'dart:io';
import 'dart:typed_data';

import 'package:ardi_studio/data/services/overlay_asset_generator.dart';
import 'package:ardi_studio/domain/models/studio_config.dart';
import 'package:test/test.dart';

void main() {
  group('OverlayAssetGenerator', () {
    const generator = OverlayAssetGenerator();

    test('buildCircleMaskPng outputs valid PNG signature and exact IHDR size', () {
      final png = generator.buildCircleMaskPng(size: 128, softEdge: true);

      // PNG magic bytes: 89 50 4E 47 0D 0A 1A 0A
      expect(
        png.sublist(0, 8),
        equals([137, 80, 78, 71, 13, 10, 26, 10]),
      );

      final header = ByteData.sublistView(png, 16, 24);
      expect(header.getUint32(0), 128);
      expect(header.getUint32(4), 128);
    });

    test('buildCircleRingPng outputs valid PNG for zero and positive border weight', () {
      final emptyRing = generator.buildCircleRingPng(
        size: 96,
        ringWeightPx: 0,
        ringColorArgb: RingSwatch.amber.argb,
      );
      final amberRing = generator.buildCircleRingPng(
        size: 96,
        ringWeightPx: 4,
        ringColorArgb: RingSwatch.amber.argb,
      );

      expect(emptyRing.sublist(0, 8), equals([137, 80, 78, 71, 13, 10, 26, 10]));
      expect(amberRing.sublist(0, 8), equals([137, 80, 78, 71, 13, 10, 26, 10]));
      expect(amberRing.length, greaterThan(emptyRing.length));
    });

    test('writeOverlayAssets writes both camera_mask.png and camera_ring.png', () async {
      final tmp = await Directory.systemTemp.createTemp('ardi_overlay_test_');
      try {
        final paths = await generator.writeOverlayAssets(
          outputDir: tmp,
          size: 120,
          ringWeightPx: 3,
          ringColorArgb: RingSwatch.cyan.argb,
          softEdge: false,
        );

        expect(await File(paths.maskPath).exists(), isTrue);
        expect(await File(paths.ringPath).exists(), isTrue);
        expect(await File(paths.maskPath).length(), greaterThan(100));
        expect(await File(paths.ringPath).length(), greaterThan(100));
      } finally {
        await tmp.delete(recursive: true);
      }
    });
  });
}
