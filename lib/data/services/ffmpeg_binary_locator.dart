import 'dart:io';

import 'package:path/path.dart' as p;

class FfmpegEnvironment {
  const FfmpegEnvironment({
    this.ffmpegPath,
    this.ffprobePath,
    this.preferredH264Encoder = 'libx264',
    this.availableHardwareEncoders = const [],
    this.videoDevices = const [],
    this.audioDevices = const [],
  });

  final String? ffmpegPath;
  final String? ffprobePath;
  final String preferredH264Encoder;
  final List<String> availableHardwareEncoders;
  final List<String> videoDevices;
  final List<String> audioDevices;

  bool get isAvailable => ffmpegPath != null && ffmpegPath!.isNotEmpty;
  bool get hasHardwareAcceleration => availableHardwareEncoders.isNotEmpty;
}

/// Locates bundled portable FFmpeg/FFprobe binaries next to `ardi_studio.exe`
/// (from the GitHub Actions Portable ZIP build) or falls back to system PATH.
class FfmpegBinaryLocator {
  const FfmpegBinaryLocator();

  Future<FfmpegEnvironment> discover() async {
    final ffmpeg = await _locateExecutable('ffmpeg');
    final ffprobe = await _locateExecutable('ffprobe');
    if (ffmpeg == null) {
      return const FfmpegEnvironment();
    }

    final hwEncoders = await _probeHardwareEncoders(ffmpeg);
    final devices = await probeDirectShowDevices(ffmpeg);

    return FfmpegEnvironment(
      ffmpegPath: ffmpeg,
      ffprobePath: ffprobe,
      preferredH264Encoder:
          hwEncoders.isNotEmpty ? hwEncoders.first : 'libx264',
      availableHardwareEncoders: hwEncoders,
      videoDevices: devices.video,
      audioDevices: devices.audio,
    );
  }

  Future<String?> _locateExecutable(String baseName) async {
    final exeName = Platform.isWindows ? '$baseName.exe' : baseName;
    final exeDir = File(Platform.resolvedExecutable).parent.path;

    final candidates = [
      p.join(exeDir, 'ffmpeg', exeName),
      p.join(exeDir, 'bin', exeName),
      p.join(exeDir, exeName),
      p.join(Directory.current.path, 'ffmpeg', exeName),
      p.join(Directory.current.path, 'tools', 'ffmpeg', exeName),
    ];

    for (final candidate in candidates) {
      if (await File(candidate).exists()) {
        return candidate;
      }
    }

    try {
      final result = await Process.run(
        Platform.isWindows ? 'where' : 'which',
        [baseName],
      );
      if (result.exitCode == 0) {
        final lines = result.stdout
            .toString()
            .split(RegExp(r'\r?\n'))
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty);
        if (lines.isNotEmpty) {
          return lines.first;
        }
      }
    } catch (_) {
      // Binary not on PATH.
    }

    return null;
  }

  /// Probes which hardware H.264 encoders BOTH exist in `ffmpeg -encoders` AND
  /// actually initialize on this machine's GPU/driver via a fast 1-frame
  /// null-sink self-test (prevents selecting `h264_nvenc` on non-NVIDIA laptops
  /// where `nvcuda.dll` is absent).
  Future<List<String>> _probeHardwareEncoders(String ffmpegPath) async {
    try {
      final res = await Process.run(ffmpegPath, ['-hide_banner', '-encoders'])
          .timeout(const Duration(seconds: 6));
      final output = '${res.stdout}\n${res.stderr}';
      const candidates = ['h264_nvenc', 'h264_qsv', 'h264_amf'];
      final compiled = candidates.where(output.contains).toList();
      if (compiled.isEmpty) return const [];

      final checks = await Future.wait(
        compiled.map((enc) async {
          final ok = await _canInitializeEncoder(ffmpegPath, enc);
          return ok ? enc : null;
        }),
      );
      return checks.whereType<String>().toList();
    } catch (_) {
      return const [];
    }
  }

  Future<bool> _canInitializeEncoder(String ffmpegPath, String encoder) async {
    try {
      final res = await Process.run(ffmpegPath, [
        '-hide_banner',
        '-v',
        'error',
        '-f',
        'lavfi',
        '-i',
        'color=c=black:s=256x144:d=0.05',
        '-frames:v',
        '1',
        '-c:v',
        encoder,
        '-pix_fmt',
        'yuv420p',
        '-f',
        'null',
        '-',
      ]).timeout(const Duration(seconds: 5));
      return res.exitCode == 0;
    } catch (_) {
      return false;
    }
  }

  /// Parses `ffmpeg -list_devices true -f dshow -i dummy` output on Windows.
  Future<({List<String> video, List<String> audio})> probeDirectShowDevices(
    String ffmpegPath,
  ) async {
    if (!Platform.isWindows) {
      return (video: const <String>[], audio: const <String>[]);
    }
    try {
      final res = await Process.run(
        ffmpegPath,
        ['-hide_banner', '-list_devices', 'true', '-f', 'dshow', '-i', 'dummy'],
      ).timeout(const Duration(seconds: 6));
      return parseDirectShowDeviceOutput('${res.stdout}\n${res.stderr}');
    } catch (_) {
      return (video: const <String>[], audio: const <String>[]);
    }
  }

  static ({List<String> video, List<String> audio})
      parseDirectShowDeviceOutput(String raw) {
    final video = <String>[];
    final audio = <String>[];
    final deviceLine = RegExp(r'"([^"]+)"\s+\((video|audio|none)\)');
    final legacyQuote = RegExp(r'"([^"]+)"');

    String? legacySection;
    for (final line in raw.split(RegExp(r'\r?\n'))) {
      if (line.contains('Alternative name')) continue;

      final modern = deviceLine.firstMatch(line);
      if (modern != null) {
        final name = modern.group(1)!;
        final kind = modern.group(2)!;
        if (kind == 'video' && !video.contains(name)) video.add(name);
        if (kind == 'audio' && !audio.contains(name)) audio.add(name);
        continue;
      }

      if (line.contains('DirectShow video devices')) {
        legacySection = 'video';
        continue;
      }
      if (line.contains('DirectShow audio devices')) {
        legacySection = 'audio';
        continue;
      }
      if (legacySection != null) {
        final match = legacyQuote.firstMatch(line);
        if (match != null) {
          final name = match.group(1)!;
          if (legacySection == 'video' && !video.contains(name)) {
            video.add(name);
          } else if (legacySection == 'audio' && !audio.contains(name)) {
            audio.add(name);
          }
        }
      }
    }

    return (video: video, audio: audio);
  }
}
