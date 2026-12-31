import 'dart:async';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import 'data/repositories/takes_repository.dart';
import 'domain/models/take_record.dart';
import 'ui/core/theme/ardi_theme.dart';
import 'ui/features/library/view_models/takes_library_view_model.dart';
import 'ui/features/library/views/takes_library_view.dart';
import 'ui/features/preview_export/view_models/export_view_model.dart';
import 'ui/features/preview_export/views/post_recording_preview_view.dart';
import 'ui/features/sources/views/device_display_selection_view.dart';
import 'ui/features/studio/view_models/studio_view_model.dart';
import 'ui/features/studio/views/recording_studio_view.dart';

enum ArdiRoute { studio, sources, previewExport, takesLibrary }

class ArdiStudioApp extends StatefulWidget {
  const ArdiStudioApp({
    super.key,
    this.takesRepository,
    this.studioViewModel,
    this.exportViewModel,
    this.takesLibraryViewModel,
    this.autoInitialize = true,
  });

  final TakesRepository? takesRepository;
  final StudioViewModel? studioViewModel;
  final ExportViewModel? exportViewModel;
  final TakesLibraryViewModel? takesLibraryViewModel;
  final bool autoInitialize;

  @override
  State<ArdiStudioApp> createState() => _ArdiStudioAppState();
}

class _ArdiStudioAppState extends State<ArdiStudioApp> {
  late final TakesRepository _repository;
  late final StudioViewModel _studioViewModel;
  late final ExportViewModel _exportViewModel;
  late final TakesLibraryViewModel _libraryViewModel;
  late final bool _ownsViewModels;

  ArdiRoute _currentRoute = ArdiRoute.studio;

  @override
  void initState() {
    super.initState();
    _repository = widget.takesRepository ??
        TakesRepository(
          documentsDirectoryProvider: getApplicationDocumentsDirectory,
        );
    _ownsViewModels = widget.studioViewModel == null;
    _studioViewModel =
        widget.studioViewModel ?? StudioViewModel(takesRepository: _repository);
    _exportViewModel =
        widget.exportViewModel ?? ExportViewModel(takesRepository: _repository);
    _libraryViewModel = widget.takesLibraryViewModel ??
        TakesLibraryViewModel(repository: _repository);

    _studioViewModel.onRecordingCompleted = (TakeRecord take) {
      _libraryViewModel.upsertTakeInMemory(take);
      _exportViewModel.updateFfmpegEnvironment(_studioViewModel.ffmpegEnv);
      unawaited(_exportViewModel.loadTake(take));
      if (mounted) {
        setState(() => _currentRoute = ArdiRoute.previewExport);
      }
    };

    _exportViewModel.onTakeExported = (TakeRecord updated) {
      _libraryViewModel.upsertTakeInMemory(updated);
    };

    if (widget.autoInitialize) {
      unawaited(_bootstrap());
    }
  }

  Future<void> _bootstrap() async {
    await _libraryViewModel.load();
    await _studioViewModel.initialize();
    _exportViewModel.updateFfmpegEnvironment(_studioViewModel.ffmpegEnv);
    if (_libraryViewModel.allTakes.isNotEmpty &&
        _exportViewModel.currentTake == null) {
      await _exportViewModel.loadTake(_libraryViewModel.allTakes.first);
    }
  }

  void _navigate(ArdiRoute route) {
    _exportViewModel.updateFfmpegEnvironment(_studioViewModel.ffmpegEnv);
    setState(() => _currentRoute = route);
  }

  Future<void> _openTakeInPreview(TakeRecord take) async {
    _exportViewModel.updateFfmpegEnvironment(_studioViewModel.ffmpegEnv);
    await _exportViewModel.loadTake(take);
    if (mounted) {
      setState(() => _currentRoute = ArdiRoute.previewExport);
    }
  }

  @override
  void dispose() {
    if (_ownsViewModels) {
      _studioViewModel.dispose();
      _exportViewModel.dispose();
      _libraryViewModel.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Ardi Studio',
      debugShowCheckedModeBanner: false,
      theme: ArdiTheme.dark(),
      home: switch (_currentRoute) {
        ArdiRoute.studio => RecordingStudioView(
            viewModel: _studioViewModel,
            onOpenSources: () => _navigate(ArdiRoute.sources),
            onOpenPreviewExport: () => _navigate(ArdiRoute.previewExport),
            onOpenTakesLibrary: () => _navigate(ArdiRoute.takesLibrary),
          ),
        ArdiRoute.sources => DeviceDisplaySelectionView(
            studioViewModel: _studioViewModel,
            onBackToStudio: () => _navigate(ArdiRoute.studio),
          ),
        ArdiRoute.previewExport => PostRecordingPreviewView(
            viewModel: _exportViewModel,
            onBackToStudio: () => _navigate(ArdiRoute.studio),
            onOpenTakesLibrary: () => _navigate(ArdiRoute.takesLibrary),
          ),
        ArdiRoute.takesLibrary => TakesLibraryView(
            viewModel: _libraryViewModel,
            onBackToStudio: () => _navigate(ArdiRoute.studio),
            onOpenTakeInPreview: _openTakeInPreview,
          ),
      },
    );
  }
}
