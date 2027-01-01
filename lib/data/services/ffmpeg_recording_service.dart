import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;

import '../../domain/models/capture_source.dart';
import '../../domain/models/studio_config.dart';
import 'ffmpeg_binary_locator.dart';
import 'ffmpeg_command_builder.dart';
import 'overlay_asset_generator.dart';
import 'webcam_preview_service.dart';

class CompletedRecordingResult {
  const CompletedRecordingResult({
    required this.rawVideoPath,
    this.thumbnailPath,
    required this.durationSeconds,
    required this.fileSizeBytes,
    required this.width,
    required this.height,
    required this.fps,
  });

  final String rawVideoPath;
  final String? thumbnailPath;
  final int durationSeconds;
  final int fileSizeBytes;
  final int width;
  final int height;
  final int fps;
}

/// Manages crash-safe multi-segment `.mkv` live capture via FFmpeg (`gdigrab` +
/// `dshow` webcam & audio) with true Pause/Resume and lossless segment concat.
class FfmpegRecordingService {
  FfmpegRecordingService({
    FfmpegCommandBuilder commandBuilder = const FfmpegCommandBuilder(),
    OverlayAssetGenerator overlayGenerator = const OverlayAssetGenerator(),
  })  : _commandBuilder = commandBuilder,
        _overlayGenerator = overlayGenerator;

  final FfmpegCommandBuilder _commandBuilder;
  final OverlayAssetGenerator _overlayGenerator;

  Process? _activeProcess;
  final List<String> _segmentPaths = [];
  Directory? _sessionTempDir;
  String? _ffmpegPath;
  String? _ffprobePath;
  String _preferredEncoder = 'libx264';
  CaptureSource? _activeSource;
  DeviceLayerConfig? _activeDeviceConfig;
  CameraLayerConfig? _activeCameraConfig;
  SoundLayerConfig? _activeSoundConfig;
  bool _hasWebcamInput = false;
  bool _hasMicInput = false;
  bool _hasSystemAudioInput = false;
  bool _useLowBandwidthWebcamSize = true;
  bool _useMjpegWebcamCodec = true;
  bool _useDdagrab = true;
  String? _maskPngPath;
  String? _ringPngPath;
  String _lastStderr = '';
  void Function(Uint8List jpegBytes)? _onLiveCameraFrame;

  bool get isProcessRunning => _activeProcess != null;
  bool get hasActiveSession => _activeProcess != null || _segmentPaths.isNotEmpty;
  String get lastStderr => _lastStderr;

  /// Starts a brand-new recording session (segment 0).
  Future<void> startSession({
    required FfmpegEnvironment environment,
    required Directory rawOutputRoot,
    required String sessionId,
    required CaptureSource source,
    required DeviceLayerConfig deviceConfig,
    required CameraLayerConfig cameraConfig,
    required SoundLayerConfig soundConfig,
    void Function(Uint8List jpegBytes)? onLiveCameraFrame,
  }) async {
    if (!environment.isAvailable) {
      throw StateError(
        'FFmpeg tidak ditemukan. Pastikan folder ffmpeg/ berada di samping ardi_studio.exe.',
      );
    }

    _ffmpegPath = environment.ffmpegPath!;
    _ffprobePath = environment.ffprobePath;
    _preferredEncoder = environment.preferredH264Encoder;
    _activeSource = source;
    _activeDeviceConfig = deviceConfig;
    _activeCameraConfig = cameraConfig;
    _activeSoundConfig = soundConfig;
    _onLiveCameraFrame = onLiveCameraFrame;
    _useLowBandwidthWebcamSize = true;
    _useMjpegWebcamCodec = true;
    _useDdagrab = source.category == CaptureSourceCategory.display;
    _segmentPaths.clear();
    _lastStderr = '';

    final sessionDir = Directory(p.join(rawOutputRoot.path, 'session_$sessionId'));
    if (!await sessionDir.exists()) {
      await sessionDir.create(recursive: true);
    }
    _sessionTempDir = sessionDir;

    // Resolve which real DirectShow devices exist on this Windows machine
    final cleanRequestedCam =
        WebcamPreviewService.normalizeFriendlyName(cameraConfig.deviceName)
            .toLowerCase();
    String? matchedDshowCam;
    if (cameraConfig.enabled && environment.videoDevices.isNotEmpty) {
      for (final d in environment.videoDevices) {
        final dClean = WebcamPreviewService.normalizeFriendlyName(d).toLowerCase();
        if (cleanRequestedCam.isNotEmpty &&
            (dClean == cleanRequestedCam ||
                dClean.contains(cleanRequestedCam) ||
                cleanRequestedCam.contains(dClean))) {
          matchedDshowCam = d;
          break;
        }
      }
      matchedDshowCam ??= environment.videoDevices.first;
    }
    if (matchedDshowCam != null) {
      _activeCameraConfig = cameraConfig.copyWith(deviceName: matchedDshowCam);
      _hasWebcamInput = true;
    } else {
      _hasWebcamInput = false;
    }

    _hasMicInput = soundConfig.enabled &&
        environment.audioDevices.any(
          (d) => d.toLowerCase() == soundConfig.micDevice.toLowerCase(),
        );
    if (soundConfig.enabled && !_hasMicInput && environment.audioDevices.isNotEmpty) {
      _activeSoundConfig = soundConfig.copyWith(
        micDevice: environment.audioDevices.first,
      );
      _hasMicInput = true;
    }

    _hasSystemAudioInput = soundConfig.enabled &&
        soundConfig.systemAudioMode != SystemAudioMode.off &&
        environment.audioDevices.any(
          (d) => d.toLowerCase() == soundConfig.systemAudioDevice.toLowerCase(),
        );

    // Pre-generate ultra-fast circular alpha mask + colored ring PNGs (<5ms)
    if (_hasWebcamInput && _activeCameraConfig != null) {
      final geom = _commandBuilder.computeCameraOverlayGeometry(
        camera: _activeCameraConfig!,
        canvasWidth: deviceConfig.resolutionPreset.width,
        canvasHeight: deviceConfig.resolutionPreset.height,
      );
      final assets = await _overlayGenerator.writeOverlayAssets(
        outputDir: sessionDir,
        size: geom.diameter,
        ringWeightPx: _activeCameraConfig!.ringWeightPx,
        ringColorArgb: _activeCameraConfig!.ringSwatch.argb,
        softEdge: _activeCameraConfig!.softBlur,
      );
      _maskPngPath = assets.maskPath;
      _ringPngPath = assets.ringPath;
    } else {
      _maskPngPath = null;
      _ringPngPath = null;
    }

    await _startNextSegment();
  }

  /// Pauses recording by gracefully flushing the current `.mkv` segment.
  Future<void> pauseSession() async {
    await _stopActiveSegmentGracefully();
  }

  /// Resumes recording by opening a fresh `.mkv` segment to be losslessly concatenated.
  Future<void> resumeSession() async {
    if (_activeProcess != null) return;
    await _startNextSegment();
  }

  /// Stops recording, concatenates segments if multiple, generates a preview
  /// thumbnail, and returns the finalized [CompletedRecordingResult].
  Future<CompletedRecordingResult> stopAndFinalize({
    required Directory rawOutputRoot,
    required String takeFileStem,
    required int elapsedSeconds,
  }) async {
    await _stopActiveSegmentGracefully();

    final ffmpeg = _ffmpegPath;
    final preset =
        _activeDeviceConfig?.resolutionPreset ?? CaptureResolutionPreset.hd720;
    final existingSegments = <String>[];
    for (final seg in _segmentPaths) {
      final f = File(seg);
      if (await f.exists() && await f.length() > 0) {
        existingSegments.add(seg);
      }
    }

    if (existingSegments.isEmpty) {
      throw StateError(
        'Rekaman tidak menghasilkan data video. Detail FFmpeg: $_lastStderr',
      );
    }

    final finalVideoPath = p.join(rawOutputRoot.path, '$takeFileStem.mkv');
    if (existingSegments.length == 1) {
      await File(existingSegments.first).copy(finalVideoPath);
    } else {
      final concatFile = File(p.join(_sessionTempDir!.path, 'concat.txt'));
      final lines = existingSegments
          .map((seg) => "file '${seg.replaceAll('\\', '/').replaceAll("'", "'\\''")}'")
          .join('\n');
      await concatFile.writeAsString(lines, flush: true);

      final concatArgs = _commandBuilder.buildConcatArgs(
        concatListFilePath: concatFile.path,
        outputPath: finalVideoPath,
      );
      final concatRes = await Process.run(ffmpeg!, concatArgs);
      if (concatRes.exitCode != 0) {
        throw StateError('Gagal menggabungkan segmen rekaman: ${concatRes.stderr}');
      }
    }

    // Generate thumbnail JPEG for Takes Library & preview fallback
    String? thumbPath;
    if (ffmpeg != null) {
      final candidateThumb = p.join(rawOutputRoot.path, '${takeFileStem}_thumb.jpg');
      final thumbArgs = _commandBuilder.buildThumbnailArgs(
        inputPath: finalVideoPath,
        outputImagePath: candidateThumb,
        atSecond: elapsedSeconds > 2 ? 1 : 0,
      );
      final thumbRes = await Process.run(ffmpeg, thumbArgs);
      if (thumbRes.exitCode == 0 && await File(candidateThumb).exists()) {
        thumbPath = candidateThumb;
      }
    }

    // Clean up temporary segment folder
    try {
      if (_sessionTempDir != null && await _sessionTempDir!.exists()) {
        await _sessionTempDir!.delete(recursive: true);
      }
    } catch (_) {}

    var finalFile = File(finalVideoPath);
    var probedDuration = await _probeDurationSeconds(finalVideoPath);

    // If the MKV trailer/duration index is missing or incomplete, run a fast
    // lossless remux so Post-Recording Preview & Export displays 1:1 playback.
    if (probedDuration == null && ffmpeg != null) {
      final repairedPath = p.join(rawOutputRoot.path, '${takeFileStem}_fixed.mkv');
      final remuxArgs = _commandBuilder.buildRemuxArgs(
        inputPath: finalVideoPath,
        outputPath: repairedPath,
      );
      final remuxRes = await Process.run(ffmpeg, remuxArgs);
      final repairedFile = File(repairedPath);
      if (remuxRes.exitCode == 0 &&
          await repairedFile.exists() &&
          await repairedFile.length() > 0) {
        if (await finalFile.exists()) {
          await finalFile.delete();
        }
        finalFile = await repairedFile.rename(finalVideoPath);
        probedDuration = await _probeDurationSeconds(finalVideoPath);
      } else if (await repairedFile.exists()) {
        await repairedFile.delete();
      }
    }

    final sizeBytes = await finalFile.exists() ? await finalFile.length() : 0;
    _segmentPaths.clear();

    return CompletedRecordingResult(
      rawVideoPath: finalVideoPath,
      thumbnailPath: thumbPath,
      durationSeconds: (probedDuration ?? elapsedSeconds).clamp(1, 86400),
      fileSizeBytes: sizeBytes,
      width: preset.width,
      height: preset.height,
      fps: preset.fps,
    );
  }

  Future<int?> _probeDurationSeconds(String videoPath) async {
    final ffprobe = _ffprobePath;
    if (ffprobe == null || ffprobe.isEmpty) return null;
    try {
      final res = await Process.run(ffprobe, [
        '-v',
        'error',
        '-show_entries',
        'format=duration',
        '-of',
        'default=noprint_wrappers=1:nokey=1',
        videoPath,
      ]).timeout(const Duration(seconds: 4));
      if (res.exitCode == 0) {
        final parsed = double.tryParse(res.stdout.toString().trim());
        if (parsed != null && parsed > 0) {
          return parsed.round().clamp(1, 86400);
        }
      }
    } catch (_) {}
    return null;
  }

  Future<void> _startNextSegment() async {
    final ffmpeg = _ffmpegPath;
    final dir = _sessionTempDir;
    if (ffmpeg == null ||
        dir == null ||
        _activeSource == null ||
        _activeDeviceConfig == null ||
        _activeCameraConfig == null ||
        _activeSoundConfig == null) {
      throw StateError('Sesi rekaman belum diinisialisasi.');
    }

    final segIndex = _segmentPaths.length.toString().padLeft(3, '0');
    final segPath = p.join(dir.path, 'seg_$segIndex.mkv');
    _segmentPaths.add(segPath);

    Future<bool> launchWithEncoder(String encoder) async {
      _lastStderr = '';
      final args = _commandBuilder.buildRecordingSegmentArgs(
        source: _activeSource!,
        deviceConfig: _activeDeviceConfig!,
        cameraConfig: _activeCameraConfig!,
        soundConfig: _activeSoundConfig!,
        outputPath: segPath,
        preferredEncoder: encoder,
        cameraMaskPngPath: _maskPngPath,
        cameraRingPngPath: _ringPngPath,
        hasWebcamInput: _hasWebcamInput,
        hasMicInput: _hasMicInput,
        hasSystemAudioInput: _hasSystemAudioInput,
        emitLiveCameraPreviewPipe: _hasWebcamInput && _onLiveCameraFrame != null,
        useLowBandwidthWebcamSize: _useLowBandwidthWebcamSize,
        useMjpegWebcamCodec: _useMjpegWebcamCodec,
        useDdagrab: _useDdagrab,
      );

      final proc = await Process.start(ffmpeg, args);
      _activeProcess = proc;

      if (_hasWebcamInput && _onLiveCameraFrame != null) {
        _attachMjpegPreviewReader(proc.stdout, _onLiveCameraFrame!);
      } else {
        proc.stdout.drain<void>().ignore();
      }

      var exitedEarly = false;
      var earlyCode = 0;
      unawaited(
        proc.exitCode.then((code) {
          exitedEarly = true;
          earlyCode = code;
          if (_activeProcess == proc) {
            _activeProcess = null;
          }
        }),
      );

      proc.stderr.transform(utf8.decoder).listen((chunk) {
        _lastStderr = (_lastStderr + chunk);
        if (_lastStderr.length > 2000) {
          _lastStderr = _lastStderr.substring(_lastStderr.length - 2000);
        }
      });

      // Give FFmpeg ~700ms to open capture inputs & initialize the video encoder.
      // If a hardware encoder fails immediately (e.g. driver error), we catch
      // it right away and transparently fall back to software libx264.
      await Future<void>.delayed(const Duration(milliseconds: 700));
      return !exitedEarly || earlyCode == 0;
    }

    var startedOk = await launchWithEncoder(_preferredEncoder);
    if (!startedOk && _useDdagrab) {
      // Fall back to gdigrab if Desktop Duplication API is unavailable.
      _useDdagrab = false;
      startedOk = await launchWithEncoder(_preferredEncoder);
    }
    if (!startedOk && _hasWebcamInput && _useMjpegWebcamCodec) {
      // Retry without forced mjpeg in case a webcam driver only exposes raw YUYV.
      _useMjpegWebcamCodec = false;
      startedOk = await launchWithEncoder(_preferredEncoder);
    }
    if (!startedOk && _hasWebcamInput && _useLowBandwidthWebcamSize) {
      // Retry without forced 640x480 in case a webcam driver rejects it.
      _useLowBandwidthWebcamSize = false;
      startedOk = await launchWithEncoder(_preferredEncoder);
    }
    if (!startedOk && _preferredEncoder != 'libx264') {
      _preferredEncoder = 'libx264';
      final fallbackOk = await launchWithEncoder('libx264');
      if (!fallbackOk) {
        throw StateError(
          'FFmpeg gagal memulai rekaman (termasuk fallback libx264). Detail: $_lastStderr',
        );
      }
    } else if (!startedOk) {
      throw StateError(
        'FFmpeg gagal memulai rekaman. Detail: $_lastStderr',
      );
    }
  }

  /// Parses a continuous MJPEG stream (`FF D8 ... FF D9`) from FFmpeg stdout
  /// and delivers each complete JPEG frame to [onFrame] for live UI rendering.
  void _attachMjpegPreviewReader(
    Stream<List<int>> stdoutStream,
    void Function(Uint8List jpegBytes) onFrame,
  ) {
    final buffer = <int>[];
    var soiIndex = -1;

    stdoutStream.listen((chunk) {
      buffer.addAll(chunk);
      // Cap buffer at 512 KB so malformed chunks can never grow unbounded
      if (buffer.length > 512 * 1024) {
        buffer.clear();
        soiIndex = -1;
        return;
      }

      while (buffer.length >= 4) {
        if (soiIndex < 0) {
          for (var i = 0; i < buffer.length - 1; i++) {
            if (buffer[i] == 0xFF && buffer[i + 1] == 0xD8) {
              soiIndex = i;
              break;
            }
          }
          if (soiIndex < 0) {
            // Keep last byte in case 0xFF straddles chunk boundary
            final last = buffer.last;
            buffer
              ..clear()
              ..add(last);
            return;
          }
          if (soiIndex > 0) {
            buffer.removeRange(0, soiIndex);
            soiIndex = 0;
          }
        }

        var eoiIndex = -1;
        for (var i = 2; i < buffer.length - 1; i++) {
          if (buffer[i] == 0xFF && buffer[i + 1] == 0xD9) {
            eoiIndex = i + 2;
            break;
          }
        }
        if (eoiIndex < 0) return;

        final frame = Uint8List.fromList(buffer.sublist(0, eoiIndex));
        buffer.removeRange(0, eoiIndex);
        soiIndex = -1;
        onFrame(frame);
      }
    }, onError: (_) {});
  }

  Future<void> _stopActiveSegmentGracefully() async {
    final proc = _activeProcess;
    _activeProcess = null;
    if (proc == null) return;

    try {
      proc.stdin.write('q\n');
      await proc.stdin.flush();
      await proc.stdin.close();
    } catch (_) {}

    try {
      await proc.exitCode.timeout(const Duration(seconds: 12));
    } on TimeoutException {
      proc.kill(ProcessSignal.sigterm);
      await proc.exitCode.timeout(
        const Duration(seconds: 2),
        onTimeout: () {
          proc.kill(ProcessSignal.sigkill);
          return -1;
        },
      );
    }
  }

  Future<void> dispose() async {
    await _stopActiveSegmentGracefully();
  }
}
