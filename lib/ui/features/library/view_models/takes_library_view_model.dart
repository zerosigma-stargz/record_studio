import 'package:flutter/foundation.dart';

import '../../../../data/repositories/takes_repository.dart';
import '../../../../domain/models/take_record.dart';

enum TakesFilter { all, exported, draft, starred }

class TakesLibraryViewModel extends ChangeNotifier {
  TakesLibraryViewModel({required TakesRepository repository})
      : _repository = repository;

  final TakesRepository _repository;

  List<TakeRecord> _allTakes = const [];
  TakesFilter _activeFilter = TakesFilter.all;
  String _searchQuery = '';
  String? _selectedTakeId;
  bool _pendingDeleteConfirm = false;

  List<TakeRecord> get allTakes => _allTakes;
  TakesFilter get activeFilter => _activeFilter;
  String get searchQuery => _searchQuery;
  bool get pendingDeleteConfirm => _pendingDeleteConfirm;

  int get starredCount => _allTakes.where((t) => t.starred).length;

  List<TakeRecord> get filteredTakes {
    final q = _searchQuery.trim().toLowerCase();
    return _allTakes.where((t) {
      final matchesFilter = switch (_activeFilter) {
        TakesFilter.all => true,
        TakesFilter.exported => t.status == TakeStatus.exported,
        TakesFilter.draft => t.status == TakeStatus.draft,
        TakesFilter.starred => t.starred,
      };
      final matchesSearch = q.isEmpty ||
          t.title.toLowerCase().contains(q) ||
          t.takeCode.toLowerCase().contains(q);
      return matchesFilter && matchesSearch;
    }).toList();
  }

  TakeRecord? get selectedTake {
    if (_allTakes.isEmpty) return null;
    if (_selectedTakeId != null) {
      final match = _allTakes.where((t) => t.id == _selectedTakeId).firstOrNull;
      if (match != null) return match;
    }
    return filteredTakes.firstOrNull ?? _allTakes.first;
  }

  Future<void> load() async {
    _allTakes = await _repository.loadTakes();
    if (_selectedTakeId == null && _allTakes.isNotEmpty) {
      _selectedTakeId = _allTakes.first.id;
    }
    notifyListeners();
  }

  void setFilter(TakesFilter filter) {
    _activeFilter = filter;
    _pendingDeleteConfirm = false;
    notifyListeners();
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  void selectTake(String id) {
    _selectedTakeId = id;
    _pendingDeleteConfirm = false;
    notifyListeners();
  }

  void upsertTakeInMemory(TakeRecord take) {
    final exists = _allTakes.any((t) => t.id == take.id);
    if (exists) {
      _allTakes = _allTakes.map((t) => t.id == take.id ? take : t).toList();
    } else {
      _allTakes = [take, ..._allTakes];
    }
    _selectedTakeId = take.id;
    notifyListeners();
  }

  Future<void> toggleStar(String takeId) async {
    final target = _allTakes.where((t) => t.id == takeId).firstOrNull;
    if (target == null) return;
    final updated = target.copyWith(starred: !target.starred);
    await _repository.updateTake(updated);
    _allTakes = _allTakes.map((t) => t.id == takeId ? updated : t).toList();
    notifyListeners();
  }

  Future<void> renameSelectedTake(String newTitle) async {
    final take = selectedTake;
    final trimmed = newTitle.trim();
    if (take == null || trimmed.isEmpty || trimmed == take.title) return;
    final updated = take.copyWith(title: trimmed);
    await _repository.updateTake(updated);
    _allTakes = _allTakes.map((t) => t.id == take.id ? updated : t).toList();
    notifyListeners();
  }

  Future<TakeRecord?> duplicateSelectedTake() async {
    final take = selectedTake;
    if (take == null) return null;
    final duplicated = await _repository.duplicateTake(take.id);
    if (duplicated != null) {
      _allTakes = await _repository.loadTakes();
      _selectedTakeId = duplicated.id;
      notifyListeners();
    }
    return duplicated;
  }

  /// Two-step delete protection matching Stitch TakesLibrary UX.
  Future<bool> requestOrConfirmDeleteSelectedTake() async {
    final take = selectedTake;
    if (take == null) return false;
    if (!_pendingDeleteConfirm) {
      _pendingDeleteConfirm = true;
      notifyListeners();
      return false;
    }
    await _repository.deleteTake(take.id);
    _pendingDeleteConfirm = false;
    _allTakes = await _repository.loadTakes();
    _selectedTakeId = _allTakes.firstOrNull?.id;
    notifyListeners();
    return true;
  }

  Future<void> openSelectedInExplorer() async {
    final take = selectedTake;
    await _repository.openInExplorer(filePath: take?.activeVideoPath);
  }
}
