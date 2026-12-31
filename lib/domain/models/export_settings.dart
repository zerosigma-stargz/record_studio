enum ExportContainerFormat {
  mp4('mp4', 'MP4 (H.264 · Ringan & Universal)', 'MP4'),
  webm('webm', 'WebM (VP8 · Hemat Memori)', 'WEBM'),
  mkv('mkv', 'MKV (H.264 · Aman Jika Crash)', 'MKV');

  const ExportContainerFormat(this.extension, this.label, this.shortTag);
  final String extension;
  final String label;
  final String shortTag;
}

enum ExportResolutionPreset {
  hd720(
    id: '720p',
    label: '720p HD (1280×720 · 30 fps)',
    shortLabel: '720p · H.264',
    badgeSuffix: '720P 30 FPS',
    width: 1280,
    height: 720,
    fps: 30,
    mbPerMinute: 17.5,
    isVertical: false,
  ),
  fhd1080(
    id: '1080p',
    label: '1080p Full HD (1920×1080 · 30 fps)',
    shortLabel: '1080p · H.264',
    badgeSuffix: '1080P 30 FPS',
    width: 1920,
    height: 1080,
    fps: 30,
    mbPerMinute: 36.5,
    isVertical: false,
  ),
  reels(
    id: 'reels',
    label: 'Instagram Reels (9:16 · 720×1280 · 30 fps)',
    shortLabel: 'Reels 9:16',
    badgeSuffix: 'REELS 9:16 · 30 FPS',
    width: 720,
    height: 1280,
    fps: 30,
    mbPerMinute: 21.5,
    isVertical: true,
  ),
  sd480(
    id: '480p',
    label: '480p SD (854×480 · 24 fps · Hemat CPU)',
    shortLabel: '480p SD',
    badgeSuffix: '480P 24 FPS',
    width: 854,
    height: 480,
    fps: 24,
    mbPerMinute: 8.8,
    isVertical: false,
  );

  const ExportResolutionPreset({
    required this.id,
    required this.label,
    required this.shortLabel,
    required this.badgeSuffix,
    required this.width,
    required this.height,
    required this.fps,
    required this.mbPerMinute,
    required this.isVertical,
  });

  final String id;
  final String label;
  final String shortLabel;
  final String badgeSuffix;
  final int width;
  final int height;
  final int fps;
  final double mbPerMinute;
  final bool isVertical;
}

class ExportSettings {
  const ExportSettings({
    required this.title,
    this.container = ExportContainerFormat.mp4,
    this.resolution = ExportResolutionPreset.hd720,
    this.includeAudioStems = false,
    this.normalizeLufs = false,
    this.fastMode = true,
    this.trimStartSeconds = 0,
    required this.trimEndSeconds,
  });

  final String title;
  final ExportContainerFormat container;
  final ExportResolutionPreset resolution;
  final bool includeAudioStems;
  final bool normalizeLufs;
  final bool fastMode;
  final int trimStartSeconds;
  final int trimEndSeconds;

  int get trimmedDurationSeconds =>
      (trimEndSeconds - trimStartSeconds).clamp(0, 86400);

  int get estimatedMegabytes {
    final minutes = trimmedDurationSeconds / 60.0;
    final stemOverhead = includeAudioStems ? minutes * 10.0 : 0.0;
    final formatFactor = container == ExportContainerFormat.webm ? 0.85 : 1.0;
    return ((minutes * resolution.mbPerMinute * formatFactor) + stemOverhead)
        .round()
        .clamp(1, 99999);
  }

  ExportSettings copyWith({
    String? title,
    ExportContainerFormat? container,
    ExportResolutionPreset? resolution,
    bool? includeAudioStems,
    bool? normalizeLufs,
    bool? fastMode,
    int? trimStartSeconds,
    int? trimEndSeconds,
  }) {
    return ExportSettings(
      title: title ?? this.title,
      container: container ?? this.container,
      resolution: resolution ?? this.resolution,
      includeAudioStems: includeAudioStems ?? this.includeAudioStems,
      normalizeLufs: normalizeLufs ?? this.normalizeLufs,
      fastMode: fastMode ?? this.fastMode,
      trimStartSeconds: trimStartSeconds ?? this.trimStartSeconds,
      trimEndSeconds: trimEndSeconds ?? this.trimEndSeconds,
    );
  }
}

enum RenderStatus { idle, rendering, completed, failed, cancelled }

class RenderProgress {
  const RenderProgress({
    this.status = RenderStatus.idle,
    this.percent = 0,
    this.currentFrame = 0,
    this.totalFrames = 0,
    this.speedMultiplier = 0,
    this.etaSeconds,
    this.stageLabel = '',
    this.outputPath,
    this.stemPaths = const [],
    this.errorMessage,
  });

  final RenderStatus status;
  final int percent;
  final int currentFrame;
  final int totalFrames;
  final double speedMultiplier;
  final int? etaSeconds;
  final String stageLabel;
  final String? outputPath;
  final List<String> stemPaths;
  final String? errorMessage;

  String get etaDisplay {
    if (status == RenderStatus.completed) return 'Selesai';
    if (status == RenderStatus.failed) return 'Gagal';
    if (status == RenderStatus.cancelled) return 'Dibatalkan';
    final speedText =
        speedMultiplier > 0 ? '${speedMultiplier.toStringAsFixed(1)}×' : '—';
    if (etaSeconds == null) return speedText;
    if (etaSeconds! <= 0) return '$speedText · Hampir selesai';
    return '$speedText · ~${etaSeconds}s tersisa';
  }

  RenderProgress copyWith({
    RenderStatus? status,
    int? percent,
    int? currentFrame,
    int? totalFrames,
    double? speedMultiplier,
    int? etaSeconds,
    String? stageLabel,
    String? outputPath,
    List<String>? stemPaths,
    String? errorMessage,
  }) {
    return RenderProgress(
      status: status ?? this.status,
      percent: percent ?? this.percent,
      currentFrame: currentFrame ?? this.currentFrame,
      totalFrames: totalFrames ?? this.totalFrames,
      speedMultiplier: speedMultiplier ?? this.speedMultiplier,
      etaSeconds: etaSeconds ?? this.etaSeconds,
      stageLabel: stageLabel ?? this.stageLabel,
      outputPath: outputPath ?? this.outputPath,
      stemPaths: stemPaths ?? this.stemPaths,
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }
}
