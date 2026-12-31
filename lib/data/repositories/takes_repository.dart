import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../../domain/models/take_record.dart';

/// Persists local Ardi Studio takes & session archive under `Documents/ArdiStudio`
/// with subfolders `raw/`, `exports/`, `snapshots/`, and atomic `library.json`.
class TakesRepository {
  TakesRepository({
    Directory? rootDirectoryOverride,
    Future<Directory> Function()? documentsDirectoryProvider,
    Uuid uuid = const Uuid(),
  })  : _rootDirectoryOverride = rootDirectoryOverride,
        _documentsDirectoryProvider = documentsDirectoryProvider,
        _uuid = uuid;

  final Directory? _rootDirectoryOverride;
  final Future<Directory> Function()? _documentsDirectoryProvider;
  final Uuid _uuid;

  Directory? _rootDir;
  List<TakeRecord> _cache = [];

  Future<Directory> getRootDirectory() async {
    if (_rootDir != null) return _rootDir!;
    Directory base;
    if (_rootDirectoryOverride != null) {
      base = _rootDirectoryOverride;
    } else if (_documentsDirectoryProvider != null) {
      base = Directory(
        p.join((await _documentsDirectoryProvider()).path, 'ArdiStudio'),
      );
    } else {
      final home = Platform.environment['USERPROFILE'] ??
          Platform.environment['HOME'] ??
          Directory.current.path;
      base = Directory(p.join(home, 'Documents', 'ArdiStudio'));
    }
    if (!await base.exists()) {
      await base.create(recursive: true);
    }
    for (final sub in const ['raw', 'exports', 'snapshots']) {
      final dir = Directory(p.join(base.path, sub));
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
    }
    _rootDir = base;
    return base;
  }

  Future<Directory> getRawDirectory() async =>
      Directory(p.join((await getRootDirectory()).path, 'raw'));

  Future<Directory> getExportsDirectory() async =>
      Directory(p.join((await getRootDirectory()).path, 'exports'));

  Future<Directory> getSnapshotsDirectory() async =>
      Directory(p.join((await getRootDirectory()).path, 'snapshots'));

  Future<File> _libraryFile() async =>
      File(p.join((await getRootDirectory()).path, 'library.json'));

  Future<List<TakeRecord>> loadTakes() async {
    final file = await _libraryFile();
    if (!await file.exists()) {
      _cache = [];
      return List.unmodifiable(_cache);
    }
    try {
      final raw = await file.readAsString();
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        _cache = decoded
            .whereType<Map<String, dynamic>>()
            .map(TakeRecord.fromJson)
            .toList();
      }
    } catch (_) {
      _cache = [];
    }
    return List.unmodifiable(_cache);
  }

  Future<void> _saveTakes() async {
    final file = await _libraryFile();
    final tmp = File('${file.path}.tmp');
    final encoded = const JsonEncoder.withIndent('  ')
        .convert(_cache.map((e) => e.toJson()).toList());
    await tmp.writeAsString(encoded, flush: true);
    if (await file.exists()) {
      await file.delete();
    }
    await tmp.rename(file.path);
  }

  String nextTakeCode() {
    final nextNum = _cache.length + 1;
    return 'TAKE ${nextNum.toString().padLeft(2, '0')}';
  }

  Future<TakeRecord> addTake(TakeRecord take) async {
    await loadTakes();
    _cache = [take, ..._cache];
    await _saveTakes();
    return take;
  }

  Future<TakeRecord> updateTake(TakeRecord updated) async {
    await loadTakes();
    _cache = _cache.map((t) => t.id == updated.id ? updated : t).toList();
    await _saveTakes();
    return updated;
  }

  Future<TakeRecord?> duplicateTake(String takeId) async {
    await loadTakes();
    final idx = _cache.indexWhere((t) => t.id == takeId);
    if (idx < 0) return null;

    final original = _cache[idx];
    final copy = original.copyWith(
      id: _uuid.v4(),
      takeCode: nextTakeCode(),
      title: '${original.title} (Copy)',
      createdAt: DateTime.now(),
      starred: false,
    );
    _cache = [copy, ..._cache];
    await _saveTakes();
    return copy;
  }

  Future<void> deleteTake(String takeId, {bool deleteFiles = true}) async {
    await loadTakes();
    final target = _cache.where((t) => t.id == takeId).firstOrNull;
    _cache = _cache.where((t) => t.id != takeId).toList();
    await _saveTakes();

    if (deleteFiles && target != null) {
      // Only remove files if no other duplicated take points to the same path
      final stillReferenced = _cache
          .expand((t) => [t.rawVideoPath, t.exportedVideoPath, t.thumbnailPath])
          .whereType<String>()
          .toSet();

      for (final path in [
        target.rawVideoPath,
        target.exportedVideoPath,
        target.thumbnailPath,
        ...target.audioStemPaths,
      ]) {
        if (path == null || path.isEmpty || stillReferenced.contains(path)) {
          continue;
        }
        try {
          final f = File(path);
          if (await f.exists()) await f.delete();
        } catch (_) {}
      }
    }
  }

  /// Opens Windows Explorer highlighting [filePath] or opening the ArdiStudio root folder.
  Future<void> openInExplorer({String? filePath}) async {
    if (!Platform.isWindows) return;
    try {
      if (filePath != null && filePath.isNotEmpty && await File(filePath).exists()) {
        await Process.start('explorer.exe', ['/select,', filePath]);
      } else {
        final root = await getRootDirectory();
        await Process.start('explorer.exe', [root.path]);
      }
    } catch (_) {}
  }
}
