import 'studio_config.dart';

enum TakeStatus {
  draft('DRAFT'),
  exported('EXPORTED');

  const TakeStatus(this.badgeLabel);
  final String badgeLabel;
}

class TakeRecord {
  const TakeRecord({
    required this.id,
    required this.takeCode,
    required this.title,
    required this.createdAt,
    required this.rawVideoPath,
    this.exportedVideoPath,
    this.thumbnailPath,
    required this.durationSeconds,
    this.trimStartSeconds = 0,
    int? trimEndSeconds,
    this.width = 1280,
    this.height = 720,
    this.fps = 30,
    this.fileSizeBytes = 0,
    this.status = TakeStatus.draft,
    this.starred = false,
    this.timestamps = const [],
    this.audioStemPaths = const [],
  }) : trimEndSeconds = trimEndSeconds ?? durationSeconds;

  final String id;
  final String takeCode;
  final String title;
  final DateTime createdAt;
  final String rawVideoPath;
  final String? exportedVideoPath;
  final String? thumbnailPath;
  final int durationSeconds;
  final int trimStartSeconds;
  final int trimEndSeconds;
  final int width;
  final int height;
  final int fps;
  final int fileSizeBytes;
  final TakeStatus status;
  final bool starred;
  final List<TimestampMarker> timestamps;
  final List<String> audioStemPaths;

  String get activeVideoPath =>
      (exportedVideoPath != null && exportedVideoPath!.isNotEmpty)
          ? exportedVideoPath!
          : rawVideoPath;

  String get resolutionTag => '${height}P · $fps FPS';

  String get formattedDuration => formatMmSs(
        (trimEndSeconds > trimStartSeconds)
            ? (trimEndSeconds - trimStartSeconds)
            : durationSeconds,
      );

  String get formattedRawDuration => formatMmSs(durationSeconds);

  String get formattedFileSize {
    if (fileSizeBytes <= 0) return '0 MB';
    final mb = fileSizeBytes / (1024 * 1024);
    if (mb < 1) {
      final kb = (fileSizeBytes / 1024).round();
      return '$kb KB';
    }
    if (mb >= 1000) {
      return '${(mb / 1024).toStringAsFixed(2)} GB';
    }
    return '${mb.round()} MB';
  }

  TakeRecord copyWith({
    String? id,
    String? takeCode,
    String? title,
    DateTime? createdAt,
    String? rawVideoPath,
    String? exportedVideoPath,
    String? thumbnailPath,
    int? durationSeconds,
    int? trimStartSeconds,
    int? trimEndSeconds,
    int? width,
    int? height,
    int? fps,
    int? fileSizeBytes,
    TakeStatus? status,
    bool? starred,
    List<TimestampMarker>? timestamps,
    List<String>? audioStemPaths,
  }) {
    return TakeRecord(
      id: id ?? this.id,
      takeCode: takeCode ?? this.takeCode,
      title: title ?? this.title,
      createdAt: createdAt ?? this.createdAt,
      rawVideoPath: rawVideoPath ?? this.rawVideoPath,
      exportedVideoPath: exportedVideoPath ?? this.exportedVideoPath,
      thumbnailPath: thumbnailPath ?? this.thumbnailPath,
      durationSeconds: durationSeconds ?? this.durationSeconds,
      trimStartSeconds: trimStartSeconds ?? this.trimStartSeconds,
      trimEndSeconds: trimEndSeconds ?? this.trimEndSeconds,
      width: width ?? this.width,
      height: height ?? this.height,
      fps: fps ?? this.fps,
      fileSizeBytes: fileSizeBytes ?? this.fileSizeBytes,
      status: status ?? this.status,
      starred: starred ?? this.starred,
      timestamps: timestamps ?? this.timestamps,
      audioStemPaths: audioStemPaths ?? this.audioStemPaths,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'takeCode': takeCode,
        'title': title,
        'createdAt': createdAt.toIso8601String(),
        'rawVideoPath': rawVideoPath,
        'exportedVideoPath': exportedVideoPath,
        'thumbnailPath': thumbnailPath,
        'durationSeconds': durationSeconds,
        'trimStartSeconds': trimStartSeconds,
        'trimEndSeconds': trimEndSeconds,
        'width': width,
        'height': height,
        'fps': fps,
        'fileSizeBytes': fileSizeBytes,
        'status': status.name,
        'starred': starred,
        'timestamps': timestamps.map((t) => t.toJson()).toList(),
        'audioStemPaths': audioStemPaths,
      };

  factory TakeRecord.fromJson(Map<String, dynamic> json) {
    final duration = (json['durationSeconds'] as num?)?.toInt() ?? 0;
    return TakeRecord(
      id: json['id'] as String? ?? '',
      takeCode: json['takeCode'] as String? ?? 'TAKE 01',
      title: json['title'] as String? ?? 'Untitled Take',
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.now(),
      rawVideoPath: json['rawVideoPath'] as String? ?? '',
      exportedVideoPath: json['exportedVideoPath'] as String?,
      thumbnailPath: json['thumbnailPath'] as String?,
      durationSeconds: duration,
      trimStartSeconds: (json['trimStartSeconds'] as num?)?.toInt() ?? 0,
      trimEndSeconds: (json['trimEndSeconds'] as num?)?.toInt() ?? duration,
      width: (json['width'] as num?)?.toInt() ?? 1280,
      height: (json['height'] as num?)?.toInt() ?? 720,
      fps: (json['fps'] as num?)?.toInt() ?? 30,
      fileSizeBytes: (json['fileSizeBytes'] as num?)?.toInt() ?? 0,
      status: TakeStatus.values.firstWhere(
        (s) => s.name == json['status'],
        orElse: () => TakeStatus.draft,
      ),
      starred: json['starred'] as bool? ?? false,
      timestamps: (json['timestamps'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(TimestampMarker.fromJson)
          .toList(),
      audioStemPaths: (json['audioStemPaths'] as List<dynamic>? ?? const [])
          .whereType<String>()
          .toList(),
    );
  }
}
