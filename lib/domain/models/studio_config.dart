enum StudioLayerType { camera, sound, device }

enum CameraAnchor {
  tl('T-LEFT', 'SNAP · TL'),
  tr('T-RIGHT', 'SNAP · TR'),
  bl('B-LEFT', 'SNAP · BL'),
  br('B-RIGHT', 'SNAP · BR'),
  free('FREE DRAG', 'FREE DRAG');

  const CameraAnchor(this.summaryLabel, this.badgeLabel);
  final String summaryLabel;
  final String badgeLabel;
}

enum RingSwatch {
  amber('AMBER', 0xFFED7E37),
  cyan('CYAN', 0xFF61D4FF),
  emerald('EMERALD', 0xFF34D399),
  peach('PEACH', 0xFFFAB894),
  chalk('CHALK', 0xFFF5ECE7),
  studioRed('STUDIO RED', 0xFFF87171);

  const RingSwatch(this.label, this.argb);
  final String label;
  final int argb;
}

enum SystemAudioMode {
  all('All Desktop Audio'),
  browser('Browser & App Audio Only'),
  off('Muted (Mic Only)');

  const SystemAudioMode(this.label);
  final String label;
}

enum CaptureRegion {
  full('Full Display Bounds'),
  crop169('Custom 16:9 Region'),
  center('Centered Safe Frame (90%)');

  const CaptureRegion(this.label);
  final String label;
}

enum CaptureResolutionPreset {
  hd720('720P · 24 FPS', '720p HD · 24 fps (Smooth & Ringan)', 1280, 720, 24),
  fhd1080('1080P · 30 FPS', '1080p Full HD · 30 fps', 1920, 1080, 30),
  sd480('480P · 24 FPS', '480p SD · 24 fps (Hemat CPU)', 854, 480, 24);

  const CaptureResolutionPreset(
    this.badge,
    this.dropdownLabel,
    this.width,
    this.height,
    this.fps,
  );

  final String badge;
  final String dropdownLabel;
  final int width;
  final int height;
  final int fps;
}

class CameraLayerConfig {
  const CameraLayerConfig({
    this.enabled = true,
    this.deviceName = '',
    this.diameterPx = 180,
    this.ringWeightPx = 3,
    this.ringSwatch = RingSwatch.amber,
    this.anchor = CameraAnchor.br,
    this.normalizedX = 0.80,
    this.normalizedY = 0.64,
    this.mirror = false,
    this.softBlur = true,
  });

  final bool enabled;
  final String deviceName;
  final int diameterPx;
  final int ringWeightPx;
  final RingSwatch ringSwatch;
  final CameraAnchor anchor;
  final double normalizedX;
  final double normalizedY;
  final bool mirror;
  final bool softBlur;

  CameraLayerConfig copyWith({
    bool? enabled,
    String? deviceName,
    int? diameterPx,
    int? ringWeightPx,
    RingSwatch? ringSwatch,
    CameraAnchor? anchor,
    double? normalizedX,
    double? normalizedY,
    bool? mirror,
    bool? softBlur,
  }) {
    return CameraLayerConfig(
      enabled: enabled ?? this.enabled,
      deviceName: deviceName ?? this.deviceName,
      diameterPx: diameterPx ?? this.diameterPx,
      ringWeightPx: ringWeightPx ?? this.ringWeightPx,
      ringSwatch: ringSwatch ?? this.ringSwatch,
      anchor: anchor ?? this.anchor,
      normalizedX: normalizedX ?? this.normalizedX,
      normalizedY: normalizedY ?? this.normalizedY,
      mirror: mirror ?? this.mirror,
      softBlur: softBlur ?? this.softBlur,
    );
  }
}

class SoundLayerConfig {
  const SoundLayerConfig({
    this.enabled = true,
    this.micDevice = '',
    this.micGainDb = 0,
    this.systemAudioMode = SystemAudioMode.all,
    this.systemAudioDevice = '',
    this.systemMixLevel = 65,
    this.autoDuck = true,
  });

  final bool enabled;
  final String micDevice;
  final int micGainDb;
  final SystemAudioMode systemAudioMode;
  final String systemAudioDevice;
  final int systemMixLevel;
  final bool autoDuck;

  String get gainLabel => '${micGainDb > 0 ? '+' : ''}$micGainDb dB';

  SoundLayerConfig copyWith({
    bool? enabled,
    String? micDevice,
    int? micGainDb,
    SystemAudioMode? systemAudioMode,
    String? systemAudioDevice,
    int? systemMixLevel,
    bool? autoDuck,
  }) {
    return SoundLayerConfig(
      enabled: enabled ?? this.enabled,
      micDevice: micDevice ?? this.micDevice,
      micGainDb: micGainDb ?? this.micGainDb,
      systemAudioMode: systemAudioMode ?? this.systemAudioMode,
      systemAudioDevice: systemAudioDevice ?? this.systemAudioDevice,
      systemMixLevel: systemMixLevel ?? this.systemMixLevel,
      autoDuck: autoDuck ?? this.autoDuck,
    );
  }
}

class DeviceLayerConfig {
  const DeviceLayerConfig({
    this.enabled = true,
    this.selectedSourceId = '',
    this.captureRegion = CaptureRegion.full,
    this.resolutionPreset = CaptureResolutionPreset.hd720,
    this.cornerRadiusPx = 16,
    this.stagePaddingPx = 0,
    this.highlightCursorClicks = true,
    this.smoothCursorMotion = true,
    this.hideDesktopNotifications = true,
    this.autoMinimizeOnRecord = true,
  });

  final bool enabled;
  final String selectedSourceId;
  final CaptureRegion captureRegion;
  final CaptureResolutionPreset resolutionPreset;
  final int cornerRadiusPx;
  final int stagePaddingPx;
  final bool highlightCursorClicks;
  final bool smoothCursorMotion;
  final bool hideDesktopNotifications;
  final bool autoMinimizeOnRecord;

  DeviceLayerConfig copyWith({
    bool? enabled,
    String? selectedSourceId,
    CaptureRegion? captureRegion,
    CaptureResolutionPreset? resolutionPreset,
    int? cornerRadiusPx,
    int? stagePaddingPx,
    bool? highlightCursorClicks,
    bool? smoothCursorMotion,
    bool? hideDesktopNotifications,
    bool? autoMinimizeOnRecord,
  }) {
    return DeviceLayerConfig(
      enabled: enabled ?? this.enabled,
      selectedSourceId: selectedSourceId ?? this.selectedSourceId,
      captureRegion: captureRegion ?? this.captureRegion,
      resolutionPreset: resolutionPreset ?? this.resolutionPreset,
      cornerRadiusPx: cornerRadiusPx ?? this.cornerRadiusPx,
      stagePaddingPx: stagePaddingPx ?? this.stagePaddingPx,
      highlightCursorClicks:
          highlightCursorClicks ?? this.highlightCursorClicks,
      smoothCursorMotion: smoothCursorMotion ?? this.smoothCursorMotion,
      hideDesktopNotifications:
          hideDesktopNotifications ?? this.hideDesktopNotifications,
      autoMinimizeOnRecord: autoMinimizeOnRecord ?? this.autoMinimizeOnRecord,
    );
  }
}

class TimestampMarker {
  const TimestampMarker({
    required this.id,
    required this.seconds,
    required this.label,
  });

  final String id;
  final int seconds;
  final String label;

  String get formattedTimecode => formatHms(seconds);

  Map<String, dynamic> toJson() => {
        'id': id,
        'seconds': seconds,
        'label': label,
      };

  factory TimestampMarker.fromJson(Map<String, dynamic> json) =>
      TimestampMarker(
        id: json['id'] as String? ?? '',
        seconds: (json['seconds'] as num?)?.toInt() ?? 0,
        label: json['label'] as String? ?? 'Marker',
      );
}

String formatHms(int totalSeconds) {
  final safe = totalSeconds < 0 ? 0 : totalSeconds;
  final h = (safe ~/ 3600).toString().padLeft(2, '0');
  final m = ((safe % 3600) ~/ 60).toString().padLeft(2, '0');
  final s = (safe % 60).toString().padLeft(2, '0');
  return '$h:$m:$s';
}

String formatMmSs(int totalSeconds) {
  final safe = totalSeconds < 0 ? 0 : totalSeconds;
  final m = (safe ~/ 60).toString().padLeft(2, '0');
  final s = (safe % 60).toString().padLeft(2, '0');
  return '$m:$s';
}
