import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../../../../data/repositories/takes_repository.dart';
import '../../../../data/services/ffmpeg_binary_locator.dart';
import '../../../../data/services/ffmpeg_export_service.dart';
import '../../../../domain/models/export_settings.dart';
import '../../../../domain/models/take_record.dart';

class ExportViewModel extends ChangeNotifier {
  ExportViewModel({
    required TakesRepository takesRepository,
    FfmpegExportService? exportService,
    this.enableMediaKit = true,
  })  : _takesRepository = takesRepository,
        _exportService = exportService ?? FfmpegExportService();

  final TakesRepository _takesRepository;
  final FfmpegExportService _exportService;
  final bool enableMediaKit;

  TakeRecord? _currentTake;
  ExportSettings _settings = const ExportSettings(
    title: 'Product Walkthrough — Take 01',
    trimStartSeconds: 0,
    trimEndSeconds: 60,
  );
  RenderProgress _progress = const RenderProgress();
  FfmpegEnvironment _ffmpegEnv = const FfmpegEnvironment();

  Player? _player;
  VideoController? _videoController;
  bool _hasLoadedMedia = false;
  bool _isPlaying = false;
  int _playbackSeconds = 0;
  double _playbackSpeed = 1.0;
  bool _isMuted = false;

  StreamSubscription<RenderProgress>? _exportSub;
  StreamSubscription<Duration>? _posSub;
  StreamSubscription<bool>? _playingSub;

  void Function(TakeRecord updatedTake)? onTakeExported;

  // ── Getters ────────────────────────────────────────────────────────────────

  TakeRecord? get currentTake => _currentTake;
  ExportSettings get settings => _settings;
  RenderProgress get progress => _progress;
  VideoController? get videoController => _videoController;
  bool get hasLoadedMedia => _hasLoadedMedia;
  bool get isPlaying => _isPlaying;
  int get playbackSeconds => _playbackSeconds;
  double get playbackSpeed => _playbackSpeed;
  bool get isMuted => _isMuted;
  bool get isExporting => _progress.status == RenderStatus.rendering;

  int get rawDurationSeconds => _currentTake?.durationSeconds ?? 60;

  // ── Setup & Take Loading ───────────────────────────────────────────────────

  void updateFfmpegEnvironment(FfmpegEnvironment env) {
    _ffmpegEnv = env;
  }

  Future<void> loadTake(TakeRecord take) async {
    await cancelExport();
    _currentTake = take;
    _progress = const RenderProgress();
    _playbackSeconds = take.trimStartSeconds;
    _isPlaying = false;

    final safeEnd = take.trimEndSeconds > take.trimStartSeconds
        ? take.trimEndSeconds
        : take.durationSeconds.clamp(1, 86400);

    _settings = ExportSettings(
      title: take.title,
      container: ExportContainerFormat.mp4,
      resolution: take.height >= 1080
          ? ExportResolutionPreset.fhd1080
          : take.height <= 480
              ? ExportResolutionPreset.sd480
              : ExportResolutionPreset.hd720,
      includeAudioStems: false,
      normalizeLufs: false,
      fastMode: true,
      trimStartSeconds: take.trimStartSeconds.clamp(0, safeEnd - 1),
      trimEndSeconds: safeEnd,
    );

    await _attachMediaPlayer(take.rawVideoPath);
    notifyListeners();
  }

  Future<void> _attachMediaPlayer(String videoPath) async {
    _hasLoadedMedia = false;
    if (!enableMediaKit || videoPath.isEmpty || !await File(videoPath).exists()) {
      return;
    }

    try {
      _player ??= Player();
      _videoController ??= VideoController(_player!);

      await _posSub?.cancel();
      await _playingSub?.cancel();

      _posSub = _player!.stream.position.listen((pos) {
        final sec = pos.inSeconds;
        if (sec != _playbackSeconds) {
          _playbackSeconds = sec;
          if (_isPlaying && sec >= _settings.trimEndSeconds) {
            unawaited(_player?.pause());
            unawaited(_player?.seek(Duration(seconds: _settings.trimStartSeconds)));
          }
          notifyListeners();
        }
      });

      _playingSub = _player!.stream.playing.listen((playing) {
        if (playing != _isPlaying) {
          _isPlaying = playing;
          notifyListeners();
        }
      });

      await _player!.open(Media(videoPath), play: false);
      await _player!.seek(Duration(seconds: _settings.trimStartSeconds));
      await _player!.setRate(_playbackSpeed);
      await _player!.setVolume(_isMuted ? 0 : 100);
      _hasLoadedMedia = true;
    } catch (_) {
      _hasLoadedMedia = false;
    }
  }

  // ── Playback Controls ──────────────────────────────────────────────────────

  Future<void> togglePlayPause() async {
    if (_hasLoadedMedia && _player != null) {
      if (_isPlaying) {
        await _player!.pause();
      } else {
        if (_playbackSeconds < _settings.trimStartSeconds ||
            _playbackSeconds >= _settings.trimEndSeconds) {
          await _player!.seek(Duration(seconds: _settings.trimStartSeconds));
        }
        await _player!.play();
      }
    } else {
      _isPlaying = !_isPlaying;
      notifyListeners();
    }
  }

  Future<void> cyclePlaybackSpeed() async {
    const speeds = [1.0, 1.5, 2.0];
    final nextIdx = (speeds.indexOf(_playbackSpeed) + 1) % speeds.length;
    _playbackSpeed = speeds[nextIdx];
    if (_hasLoadedMedia && _player != null) {
      await _player!.setRate(_playbackSpeed);
    }
    notifyListeners();
  }

  Future<void> toggleMute() async {
    _isMuted = !_isMuted;
    if (_hasLoadedMedia && _player != null) {
      await _player!.setVolume(_isMuted ? 0 : 100);
    }
    notifyListeners();
  }

  // ── Trim & Export Settings ─────────────────────────────────────────────────

  void setTrimIn(int seconds) {
    final maxIn = (_settings.trimEndSeconds - 1).clamp(0, rawDurationSeconds);
    final clamped = seconds.clamp(0, maxIn);
    _settings = _settings.copyWith(trimStartSeconds: clamped);
    if (_playbackSeconds < clamped) {
      _playbackSeconds = clamped;
      if (_hasLoadedMedia && _player != null) {
        unawaited(_player!.seek(Duration(seconds: clamped)));
      }
    }
    notifyListeners();
  }

  void setTrimOut(int seconds) {
    final minOut = (_settings.trimStartSeconds + 1).clamp(1, rawDurationSeconds);
    final clamped = seconds.clamp(minOut, rawDurationSeconds);
    _settings = _settings.copyWith(trimEndSeconds: clamped);
    if (_playbackSeconds > clamped) {
      _playbackSeconds = clamped;
      if (_hasLoadedMedia && _player != null) {
        unawaited(_player!.seek(Duration(seconds: clamped)));
      }
    }
    notifyListeners();
  }

  void resetTrim() {
    _settings = _settings.copyWith(
      trimStartSeconds: 0,
      trimEndSeconds: rawDurationSeconds.clamp(1, 86400),
    );
    _playbackSeconds = 0;
    if (_hasLoadedMedia && _player != null) {
      unawaited(_player!.seek(Duration.zero));
    }
    notifyListeners();
  }

  void updateTitle(String title) {
    _settings = _settings.copyWith(title: title);
    notifyListeners();
  }

  void updateContainer(ExportContainerFormat format) {
    _settings = _settings.copyWith(container: format);
    notifyListeners();
  }

  void updateResolution(ExportResolutionPreset preset) {
    _settings = _settings.copyWith(resolution: preset);
    notifyListeners();
  }

  void toggleIncludeAudioStems(bool value) {
    _settings = _settings.copyWith(includeAudioStems: value);
    notifyListeners();
  }

  void toggleNormalizeLufs(bool value) {
    _settings = _settings.copyWith(normalizeLufs: value);
    notifyListeners();
  }

  void toggleFastMode(bool value) {
    _settings = _settings.copyWith(fastMode: value);
    notifyListeners();
  }

  // ── Render & Export Execution ──────────────────────────────────────────────

  Future<void> startExport() async {
    if (isExporting) return;
    final take = _currentTake;
    if (take == null || take.rawVideoPath.isEmpty) {
      _progress = const RenderProgress(
        status: RenderStatus.failed,
        stageLabel: 'Belum ada rekaman',
        errorMessage:
            'Rekam video terlebih dahulu di Recording Studio sebelum melakukan render & export.',
      );
      notifyListeners();
      return;
    }

    if (_isPlaying && _player != null) {
      await _player!.pause();
    }

    final exportsDir = await _takesRepository.getExportsDirectory();

    await _exportSub?.cancel();
    _exportSub = _exportService
        .exportVideo(
          environment: _ffmpegEnv,
          inputVideoPath: take.rawVideoPath,
          exportsDirectory: exportsDir,
          settings: _settings,
        )
        .listen((update) async {
      _progress = update;
      notifyListeners();

      if (update.status == RenderStatus.completed && update.outputPath != null) {
        final outFile = File(update.outputPath!);
        final size = await outFile.exists() ? await outFile.length() : take.fileSizeBytes;
        final updatedTake = take.copyWith(
          title: _settings.title.trim().isEmpty ? take.title : _settings.title.trim(),
          exportedVideoPath: update.outputPath,
          trimStartSeconds: _settings.trimStartSeconds,
          trimEndSeconds: _settings.trimEndSeconds,
          width: _settings.resolution.width,
          height: _settings.resolution.height,
          fps: _settings.resolution.fps,
          fileSizeBytes: size,
          status: TakeStatus.exported,
          audioStemPaths: update.stemPaths,
        );
        _currentTake = updatedTake;
        await _takesRepository.updateTake(updatedTake);
        onTakeExported?.call(updatedTake);
        notifyListeners();
      }
    });
  }

  Future<void> cancelExport() async {
    await _exportService.cancelExport();
    await _exportSub?.cancel();
    _exportSub = null;
  }

  Future<void> openExportedFileLocation() async {
    final path = _progress.outputPath ?? _currentTake?.activeVideoPath;
    await _takesRepository.openInExplorer(filePath: path);
  }

  @override
  void dispose() {
    unawaited(_exportSub?.cancel());
    unawaited(_posSub?.cancel());
    unawaited(_playingSub?.cancel());
    unawaited(_player?.dispose());
    super.dispose();
  }
}
