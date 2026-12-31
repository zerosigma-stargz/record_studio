import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:path/path.dart' as p;

import '../../../../data/repositories/takes_repository.dart';
import '../../../../data/services/ffmpeg_binary_locator.dart';
import '../../../../data/services/ffmpeg_command_builder.dart';
import '../../../../data/services/ffmpeg_export_service.dart';
import '../../../../domain/models/export_settings.dart';
import '../../../../domain/models/take_record.dart';

class ExportViewModel extends ChangeNotifier {
  ExportViewModel({
    required TakesRepository takesRepository,
    FfmpegExportService? exportService,
    FfmpegCommandBuilder commandBuilder = const FfmpegCommandBuilder(),
    this.enableMediaKit = true,
  })  : _takesRepository = takesRepository,
        _exportService = exportService ?? FfmpegExportService(),
        _commandBuilder = commandBuilder;

  final TakesRepository _takesRepository;
  final FfmpegExportService _exportService;
  final FfmpegCommandBuilder _commandBuilder;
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
  bool _isCompleted = false;
  int _playbackMs = 0;
  int _mediaDurationMs = 0;
  double _playbackSpeed = 1.0;
  bool _isMuted = false;
  bool _loopTrimOnly = false;
  String? _playbackError;
  List<Uint8List> _filmstripFrames = const [];
  bool _isLoadingFilmstrip = false;
  bool _disposed = false;

  StreamSubscription<RenderProgress>? _exportSub;
  StreamSubscription<Duration>? _posSub;
  StreamSubscription<Duration>? _durSub;
  StreamSubscription<bool>? _playingSub;
  StreamSubscription<bool>? _completedSub;
  StreamSubscription<String>? _errorSub;

  void Function(TakeRecord updatedTake)? onTakeExported;

  // ── Getters ────────────────────────────────────────────────────────────────

  TakeRecord? get currentTake => _currentTake;
  ExportSettings get settings => _settings;
  RenderProgress get progress => _progress;
  VideoController? get videoController => _videoController;
  bool get hasLoadedMedia => _hasLoadedMedia;
  bool get isPlaying => _isPlaying;
  int get playbackMs => _playbackMs;
  int get playbackSeconds => (_playbackMs / 1000.0).floor();
  double get playbackSpeed => _playbackSpeed;
  bool get isMuted => _isMuted;
  bool get loopTrimOnly => _loopTrimOnly;
  String? get playbackError => _playbackError;
  List<Uint8List> get filmstripFrames => _filmstripFrames;
  bool get isLoadingFilmstrip => _isLoadingFilmstrip;
  bool get isExporting => _progress.status == RenderStatus.rendering;

  int get rawDurationSeconds {
    if (_mediaDurationMs > 0) {
      return (_mediaDurationMs / 1000.0).ceil().clamp(1, 86400);
    }
    return (_currentTake?.durationSeconds ?? 60).clamp(1, 86400);
  }

  int get totalDurationMs {
    if (_mediaDurationMs > 0) return _mediaDurationMs;
    return rawDurationSeconds * 1000;
  }

  double get playheadFraction {
    final total = totalDurationMs;
    if (total <= 0) return 0.0;
    return (_playbackMs / total).clamp(0.0, 1.0);
  }

  // ── Setup & Take Loading ───────────────────────────────────────────────────

  void updateFfmpegEnvironment(FfmpegEnvironment env) {
    _ffmpegEnv = env;
  }

  Future<void> loadTake(TakeRecord take) async {
    await cancelExport();
    _currentTake = take;
    _progress = const RenderProgress();
    _mediaDurationMs = take.durationSeconds.clamp(1, 86400) * 1000;
    _playbackMs = take.trimStartSeconds.clamp(0, take.durationSeconds) * 1000;
    _isPlaying = false;
    _isCompleted = false;
    _playbackError = null;
    _filmstripFrames = const [];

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
      trimStartSeconds: take.trimStartSeconds.clamp(0, (safeEnd - 1).clamp(0, safeEnd)),
      trimEndSeconds: safeEnd,
    );

    _safeNotify();
    await _attachMediaPlayer(take.rawVideoPath);
    unawaited(_loadFilmstripThumbnails(take.rawVideoPath));
    _safeNotify();
  }

  Future<void> _attachMediaPlayer(String videoPath) async {
    _hasLoadedMedia = false;
    _playbackError = null;
    if (!enableMediaKit || videoPath.isEmpty || !await File(videoPath).exists()) {
      return;
    }

    try {
      _player ??= Player(
        configuration: const PlayerConfiguration(
          title: 'Ardi Studio Preview',
        ),
      );
      _videoController ??= VideoController(_player!);

      await _posSub?.cancel();
      await _durSub?.cancel();
      await _playingSub?.cancel();
      await _completedSub?.cancel();
      await _errorSub?.cancel();

      _durSub = _player!.stream.duration.listen((dur) {
        final ms = dur.inMilliseconds;
        if (ms > 0 && ms != _mediaDurationMs) {
          _mediaDurationMs = ms;
          final secCeil = (ms / 1000.0).ceil().clamp(1, 86400);
          // Keep trimEnd aligned if it exceeded actual media length
          if (_settings.trimEndSeconds > secCeil ||
              (_settings.trimStartSeconds == 0 &&
                  _settings.trimEndSeconds == _currentTake?.durationSeconds)) {
            _settings = _settings.copyWith(
              trimStartSeconds:
                  _settings.trimStartSeconds.clamp(0, (secCeil - 1).clamp(0, secCeil)),
              trimEndSeconds: secCeil,
            );
          }
          _safeNotify();
        }
      });

      _posSub = _player!.stream.position.listen((pos) {
        final ms = pos.inMilliseconds.clamp(0, totalDurationMs);
        if ((ms - _playbackMs).abs() >= 40 || ms == 0) {
          _playbackMs = ms;
          if (_isPlaying &&
              _loopTrimOnly &&
              ms >= _settings.trimEndSeconds * 1000) {
            unawaited(
              _player?.seek(Duration(seconds: _settings.trimStartSeconds)),
            );
          }
          _safeNotify();
        }
      });

      _playingSub = _player!.stream.playing.listen((playing) {
        if (playing != _isPlaying) {
          _isPlaying = playing;
          if (playing) _isCompleted = false;
          _safeNotify();
        }
      });

      _completedSub = _player!.stream.completed.listen((done) {
        _isCompleted = done;
        if (done) {
          _isPlaying = false;
          _playbackMs = totalDurationMs;
          _safeNotify();
        }
      });

      _errorSub = _player!.stream.error.listen((err) {
        if (err.trim().isNotEmpty) {
          _playbackError = err;
          _safeNotify();
        }
      });

      await _player!.open(Media(videoPath), play: false);
      await _player!.setRate(_playbackSpeed);
      await _player!.setVolume(_isMuted ? 0 : 100);
      if (_settings.trimStartSeconds > 0) {
        await _player!.seek(Duration(seconds: _settings.trimStartSeconds));
      }
      _hasLoadedMedia = true;
    } catch (e) {
      _hasLoadedMedia = false;
      _playbackError = 'Gagal membuka preview video: $e';
    }
  }

  Future<void> _loadFilmstripThumbnails(String videoPath) async {
    if (_disposed ||
        !_ffmpegEnv.isAvailable ||
        videoPath.isEmpty ||
        !await File(videoPath).exists()) {
      return;
    }

    _isLoadingFilmstrip = true;
    _safeNotify();

    Directory? tempDir;
    try {
      tempDir = await Directory.systemTemp.createTemp('ardi_filmstrip_');
      final pattern = p.join(tempDir.path, 'frame_%02d.jpg');
      final args = _commandBuilder.buildFilmstripArgs(
        inputPath: videoPath,
        outputPattern: pattern,
        durationSeconds: totalDurationMs / 1000.0,
        frameCount: 8,
      );
      final res = await Process.run(_ffmpegEnv.ffmpegPath!, args)
          .timeout(const Duration(seconds: 6));
      if (res.exitCode == 0 && !_disposed) {
        final files = tempDir
            .listSync()
            .whereType<File>()
            .where((f) => f.path.endsWith('.jpg'))
            .toList()
          ..sort((a, b) => a.path.compareTo(b.path));
        final loaded = <Uint8List>[];
        for (final f in files) {
          final bytes = await f.readAsBytes();
          if (bytes.isNotEmpty) loaded.add(bytes);
        }
        if (!_disposed && loaded.isNotEmpty) {
          _filmstripFrames = loaded;
        }
      }
    } catch (_) {
      // Non-fatal: timeline lane works cleanly even without filmstrip thumbnails.
    } finally {
      _isLoadingFilmstrip = false;
      try {
        if (tempDir != null && await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      } catch (_) {}
      _safeNotify();
    }
  }

  // ── Flexible Playback & Timeline Scrubbing Controls ────────────────────────

  Future<void> togglePlayPause() async {
    if (_hasLoadedMedia && _player != null) {
      if (_isPlaying) {
        await _player!.pause();
      } else {
        if (_loopTrimOnly) {
          final startMs = _settings.trimStartSeconds * 1000;
          final endMs = _settings.trimEndSeconds * 1000;
          if (_playbackMs < startMs || _playbackMs >= endMs - 150 || _isCompleted) {
            await _player!.seek(Duration(milliseconds: startMs));
            _playbackMs = startMs;
          }
        } else if (_isCompleted || _playbackMs >= totalDurationMs - 200) {
          await _player!.seek(Duration.zero);
          _playbackMs = 0;
        }
        _isCompleted = false;
        await _player!.play();
      }
    } else {
      _isPlaying = !_isPlaying;
      _safeNotify();
    }
  }

  /// Smoothly seeks the video playhead to [ms] anywhere along the full raw video.
  Future<void> seekToMs(int ms) async {
    final clamped = ms.clamp(0, totalDurationMs);
    _playbackMs = clamped;
    _isCompleted = false;
    _safeNotify();
    if (_hasLoadedMedia && _player != null) {
      await _player!.seek(Duration(milliseconds: clamped));
    }
  }

  /// Steps forward or backward by [deltaSeconds] (e.g. -5, -1, +1, +5).
  Future<void> stepBySeconds(int deltaSeconds) async {
    await seekToMs(_playbackMs + deltaSeconds * 1000);
  }

  Future<void> jumpToStart() => seekToMs(0);

  Future<void> jumpToTrimIn() => seekToMs(_settings.trimStartSeconds * 1000);

  Future<void> jumpToTrimOut() => seekToMs(_settings.trimEndSeconds * 1000);

  void toggleLoopTrimOnly() {
    _loopTrimOnly = !_loopTrimOnly;
    _safeNotify();
  }

  /// Sets Trim In directly to the current playhead position so users can browse
  /// scenes freely and press `I` (or click Set In) where the good scene begins.
  void setTrimInAtPlayhead() {
    setTrimIn(playbackSeconds);
  }

  /// Sets Trim Out directly to the current playhead position so users can press
  /// `O` (or click Set Out) right where the kept scene ends.
  void setTrimOutAtPlayhead() {
    final target = playbackSeconds <= _settings.trimStartSeconds
        ? _settings.trimStartSeconds + 1
        : playbackSeconds;
    setTrimOut(target);
  }

  Future<void> cyclePlaybackSpeed() async {
    const speeds = [1.0, 1.5, 2.0];
    final nextIdx = (speeds.indexOf(_playbackSpeed) + 1) % speeds.length;
    _playbackSpeed = speeds[nextIdx];
    if (_hasLoadedMedia && _player != null) {
      await _player!.setRate(_playbackSpeed);
    }
    _safeNotify();
  }

  Future<void> toggleMute() async {
    _isMuted = !_isMuted;
    if (_hasLoadedMedia && _player != null) {
      await _player!.setVolume(_isMuted ? 0 : 100);
    }
    _safeNotify();
  }

  // ── Trim & Export Settings ─────────────────────────────────────────────────

  void setTrimIn(int seconds) {
    final maxIn = (_settings.trimEndSeconds - 1).clamp(0, rawDurationSeconds);
    final clamped = seconds.clamp(0, maxIn);
    _settings = _settings.copyWith(trimStartSeconds: clamped);
    _safeNotify();
  }

  void setTrimOut(int seconds) {
    final minOut = (_settings.trimStartSeconds + 1).clamp(1, rawDurationSeconds);
    final clamped = seconds.clamp(minOut, rawDurationSeconds);
    _settings = _settings.copyWith(trimEndSeconds: clamped);
    _safeNotify();
  }

  void resetTrim() {
    _settings = _settings.copyWith(
      trimStartSeconds: 0,
      trimEndSeconds: rawDurationSeconds.clamp(1, 86400),
    );
    _playbackMs = 0;
    if (_hasLoadedMedia && _player != null) {
      unawaited(_player!.seek(Duration.zero));
    }
    _safeNotify();
  }

  void updateTitle(String title) {
    _settings = _settings.copyWith(title: title);
    _safeNotify();
  }

  void updateContainer(ExportContainerFormat format) {
    _settings = _settings.copyWith(container: format);
    _safeNotify();
  }

  void updateResolution(ExportResolutionPreset preset) {
    _settings = _settings.copyWith(resolution: preset);
    _safeNotify();
  }

  void toggleIncludeAudioStems(bool value) {
    _settings = _settings.copyWith(includeAudioStems: value);
    _safeNotify();
  }

  void toggleNormalizeLufs(bool value) {
    _settings = _settings.copyWith(normalizeLufs: value);
    _safeNotify();
  }

  void toggleFastMode(bool value) {
    _settings = _settings.copyWith(fastMode: value);
    _safeNotify();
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
      _safeNotify();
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
      _safeNotify();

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
        _safeNotify();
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

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_exportSub?.cancel());
    unawaited(_posSub?.cancel());
    unawaited(_durSub?.cancel());
    unawaited(_playingSub?.cancel());
    unawaited(_completedSub?.cancel());
    unawaited(_errorSub?.cancel());
    unawaited(_player?.dispose());
    super.dispose();
  }
}
