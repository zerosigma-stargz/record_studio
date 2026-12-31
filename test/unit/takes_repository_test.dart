import 'dart:io';

import 'package:ardi_studio/data/repositories/takes_repository.dart';
import 'package:ardi_studio/domain/models/take_record.dart';
import 'package:test/test.dart';

void main() {
  group('TakesRepository', () {
    late Directory tempRoot;
    late TakesRepository repository;

    setUp(() async {
      tempRoot = await Directory.systemTemp.createTemp('ardi_takes_repo_test_');
      repository = TakesRepository(rootDirectoryOverride: tempRoot);
    });

    tearDown(() async {
      if (await tempRoot.exists()) {
        await tempRoot.delete(recursive: true);
      }
    });

    test('creates raw, exports, snapshots folders and persists CRUD to library.json', () async {
      final root = await repository.getRootDirectory();
      expect(await Directory('${root.path}/raw').exists(), isTrue);
      expect(await Directory('${root.path}/exports').exists(), isTrue);
      expect(await Directory('${root.path}/snapshots').exists(), isTrue);

      final rawFile = File('${root.path}/raw/sample.mkv');
      await rawFile.writeAsBytes([1, 2, 3, 4]);

      final take = TakeRecord(
        id: 'take-1',
        takeCode: 'TAKE 01',
        title: 'Product Walkthrough',
        createdAt: DateTime(2026, 12, 31, 10, 0),
        rawVideoPath: rawFile.path,
        durationSeconds: 120,
        fileSizeBytes: 12 * 1024 * 1024,
      );

      await repository.addTake(take);
      var loaded = await repository.loadTakes();
      expect(loaded, hasLength(1));
      expect(loaded.first.title, 'Product Walkthrough');

      // Update / star / export status
      await repository.updateTake(
        take.copyWith(starred: true, status: TakeStatus.exported),
      );
      loaded = await repository.loadTakes();
      expect(loaded.first.starred, isTrue);
      expect(loaded.first.status, TakeStatus.exported);

      // Duplicate take (must share raw file safely)
      final dup = await repository.duplicateTake(take.id);
      expect(dup, isNotNull);
      expect(dup!.title, 'Product Walkthrough (Copy)');
      loaded = await repository.loadTakes();
      expect(loaded, hasLength(2));

      // Deleting original must keep raw file because duplicate still references it
      await repository.deleteTake(take.id, deleteFiles: true);
      expect(await rawFile.exists(), isTrue);

      // Deleting the last reference cleans up the raw file
      await repository.deleteTake(dup.id, deleteFiles: true);
      expect(await rawFile.exists(), isFalse);
      expect(await repository.loadTakes(), isEmpty);
    });
  });
}
