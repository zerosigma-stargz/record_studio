import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../../domain/models/export_settings.dart';
import 'ffmpeg_binary_locator.dart';
import 'ffmpeg_command_builder.dart';

/// Executes FFmpeg post-recording trim, scaling/Reels framing, -14 LUFS loudness
/// normalization, optional WAV stems extraction, and real-time progress streaming.
class FfmpegExportService {
  FfmpegExportService({
    FfmpegCommandBuilder commandBuilder = const FfmpegCommandBuilder(),
  }) : _commandBuilder = commandBuilder;

  final FfmpegCommandBuilder _commandBuilder;

  Process? _activeProcess;
  bool _cancelled = false;

  bool get isExporting => _activeProcess != null;

  /// Cancels any currently running FFmpeg render process.
  Future<void> cancelExport() async {
    _cancelled = true;
    final proc = _activeProcess;
    _activeProcess = null;
    if (proc != null) {
      try {
        proc.kill(ProcessSignal.sigterm);
      } catch (_) {}
    }
  }

  /// Renders [inputVideoPath] into [exportsDirectory] according to [settings],
  /// emitting live [RenderProgress] updates parsed from FFmpeg `-progress pipe:1`.
  Stream<RenderProgress> exportVideo({
    required FfmpegEnvironment environment,
    required String inputVideoPath,
    required Directory exportsDirectory,
    required ExportSettings settings,
  }) async* {
    _cancelled = false;

    if (settings.trimmedDurationSeconds <= 0) {
      yield const RenderProgress(
        status: RenderStatus.failed,
        stageLabel: 'Render dihentikan',
        errorMessage:
            'Durasi trim tidak valid (0 detik). Geser Trim In & Trim Out terlebih dahulu.',
      );
      return;
    }

    if (!environment.isAvailable) {
      yield const RenderProgress(
        status: RenderStatus.failed,
        stageLabel: 'FFmpeg Tidak Tersedia',
        errorMessage:
            'File ffmpeg.exe tidak ditemukan. Jalankan Ardi Studio dari paket Portable ZIP atau pasang FFmpeg di PATH.',
      );
      return;
    }

    final inputFile = File(inputVideoPath);
    if (!await inputFile.exists()) {
      yield RenderProgress(
        status: RenderStatus.failed,
        stageLabel: 'File Sumber Tidak Ditemukan',
        errorMessage: 'Berkas rekaman mentah tidak ditemukan: $inputVideoPath',
      );
      return;
    }

    if (!await exportsDirectory.exists()) {
      await exportsDirectory.create(recursive: true);
    }

    final safeStem = _sanitizeFileName(settings.title);
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final outputPath = p.join(
      exportsDirectory.path,
      '${safeStem}_$timestamp.${settings.container.extension}',
    );

    final totalFrames =
        (settings.trimmedDurationSeconds * settings.resolution.fps).clamp(24, 9999999);

    yield RenderProgress(
      status: RenderStatus.rendering,
      percent: 1,
      currentFrame: 0,
      totalFrames: totalFrames,
      stageLabel: 'Inisialisasi FFmpeg & baca layer...',
    );

    final hasAudio = await _probeHasAudioStream(
      ffprobePath: environment.ffprobePath,
      inputPath: inputVideoPath,
    );

    // Run export; if a hardware H.264 encoder fails to initialize on this GPU,
    // automatically retry once with reliable software libx264.
    var activeEncoder = environment.preferredH264Encoder;
    for (var attempt = 0; attempt < 2; attempt++) {
      final args = _commandBuilder.buildExportArgs(
        inputPath: inputVideoPath,
        outputPath: outputPath,
        settings: settings,
        preferredEncoder: activeEncoder,
        hasAudioStream: hasAudio,
      );

      final stderrBuffer = StringBuffer();
      final progressController = StreamController<RenderProgress>();
      var shouldRetryWithCpu = false;

      try {
        final proc = await Process.start(environment.ffmpegPath!, args);
        _activeProcess = proc;

        proc.stderr.transform(utf8.decoder).listen(stderrBuffer.write);

        final currentBlock = <String, String>{};
        proc.stdout
            .transform(utf8.decoder)
            .transform(const LineSplitter())
            .listen((line) {
          final sep = line.indexOf('=');
          if (sep <= 0) return;
          final key = line.substring(0, sep).trim();
          final value = line.substring(sep + 1).trim();
          currentBlock[key] = value;

          if (key == 'progress') {
            final parsed = _commandBuilder.parseProgressBlock(
              kv: Map<String, String>.from(currentBlock),
              totalFrames: totalFrames,
              targetDurationSeconds: settings.trimmedDurationSeconds,
              settings: settings,
            );
            if (!progressController.isClosed) {
              // Keep percent at 95% max until process exit & optional WAV stems complete
              final cappedPct = parsed.percent >= 100 ? 96 : parsed.percent;
              progressController.add(
                parsed.copyWith(
                  status: RenderStatus.rendering,
                  percent: cappedPct,
                ),
              );
            }
            currentBlock.clear();
          }
        });

        unawaited(
          proc.exitCode.then((code) async {
            _activeProcess = null;
            if (_cancelled) {
              if (!progressController.isClosed) {
                progressController.add(
                  const RenderProgress(
                    status: RenderStatus.cancelled,
                    stageLabel: 'Render dibatalkan',
                    errorMessage:
                        'Proses render dibatalkan oleh pengguna sebelum selesai.',
                  ),
                );
                await progressController.close();
              }
              return;
            }

            if (code != 0) {
              if (attempt == 0 &&
                  activeEncoder != 'libx264' &&
                  settings.container != ExportContainerFormat.webm) {
                shouldRetryWithCpu = true;
                if (!progressController.isClosed) {
                  progressController.add(
                    RenderProgress(
                      status: RenderStatus.rendering,
                      percent: 2,
                      currentFrame: 0,
                      totalFrames: totalFrames,
                      stageLabel: 'Beralih ke encoder CPU (libx264)...',
                    ),
                  );
                  await progressController.close();
                }
                return;
              }
              final errSummary = stderrBuffer.toString().trim();
              if (!progressController.isClosed) {
                progressController.add(
                  RenderProgress(
                    status: RenderStatus.failed,
                    stageLabel: 'Render dihentikan',
                    errorMessage: errSummary.isNotEmpty
                        ? errSummary.split('\n').last
                        : 'FFmpeg berhenti dengan kode error $code.',
                  ),
                );
                await progressController.close();
              }
              return;
            }

            // Optional WAV audio stem export
            final stemPaths = <String>[];
            if (settings.includeAudioStems && hasAudio) {
              if (!progressController.isClosed) {
                progressController.add(
                  RenderProgress(
                    status: RenderStatus.rendering,
                    percent: 97,
                    currentFrame: totalFrames,
                    totalFrames: totalFrames,
                    stageLabel: 'Extracting audio stems (WAV)...',
                  ),
                );
              }
              final wavPath = p.join(
                exportsDirectory.path,
                '${safeStem}_${timestamp}_audio_stem.wav',
              );
              final stemArgs = _commandBuilder.buildAudioStemExtractArgs(
                inputPath: inputVideoPath,
                outputWavPath: wavPath,
                trimStartSeconds: settings.trimStartSeconds,
                durationSeconds: settings.trimmedDurationSeconds,
                normalizeLufs: settings.normalizeLufs,
              );
              final stemRes =
                  await Process.run(environment.ffmpegPath!, stemArgs);
              if (stemRes.exitCode == 0 && await File(wavPath).exists()) {
                stemPaths.add(wavPath);
              }
            }

            if (!progressController.isClosed) {
              progressController.add(
                RenderProgress(
                  status: RenderStatus.completed,
                  percent: 100,
                  currentFrame: totalFrames,
                  totalFrames: totalFrames,
                  stageLabel: 'Export Selesai',
                  outputPath: outputPath,
                  stemPaths: stemPaths,
                ),
              );
              await progressController.close();
            }
          }),
        );

        yield* progressController.stream;
      } catch (e) {
        _activeProcess = null;
        yield RenderProgress(
          status: RenderStatus.failed,
          stageLabel: 'Render dihentikan',
          errorMessage: 'Gagal menjalankan FFmpeg: $e',
        );
        return;
      }

      if (shouldRetryWithCpu) {
        activeEncoder = 'libx264';
        continue;
      }
      return;
    }
  }

  Future<bool> _probeHasAudioStream({
    required String? ffprobePath,
    required String inputPath,
  }) async {
    if (ffprobePath == null || ffprobePath.isEmpty) return true;
    try {
      final res = await Process.run(ffprobePath, [
        '-v',
        'error',
        '-select_streams',
        'a',
        '-show_entries',
        'stream=index',
        '-of',
        'csv=p=0',
        inputPath,
      ]);
      return res.stdout.toString().trim().isNotEmpty;
    } catch (_) {
      return true;
    }
  }

  static String _sanitizeFileName(String raw) {
    final cleaned = raw
        .trim()
        .replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1F]'), '_')
        .replaceAll(RegExp(r'\s+'), '_');
    return cleaned.isEmpty ? 'ArdiStudio_Export' : cleaned;
  }
}
