import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';
import 'package:window_manager/window_manager.dart';

import '../../../../data/repositories/takes_repository.dart';
import '../../../../data/services/ffmpeg_binary_locator.dart';
import '../../../../data/services/ffmpeg_recording_service.dart';
import '../../../../data/services/hotkey_service.dart';
import '../../../../data/services/webcam_preview_service.dart';
import '../../../../data/services/win32_audio_meter_service.dart';
import '../../../../data/services/win32_capture_source_service.dart';
import '../../../../domain/models/capture_source.dart';
import '../../../../domain/models/studio_config.dart';
import '../../../../domain/models/take_record.dart';

enum StudioRecordingState { idle, countdown, recording, paused, finalizing }

class StudioViewModel extends ChangeNotifier {
  StudioViewModel({
    required TakesRepository takesRepository,
    Win32CaptureSourceService? captureSourceService,
    WebcamPreviewService? webcamService,
    FfmpegBinaryLocator? binaryLocator,
    FfmpegRecordingService? recordingService,
    HotkeyService? hotkeyService,
    Win32AudioMeterService? audioMeterService,
    List<CaptureSource> initialSources = const [],
    this.enableWindowMinimize = true,
    this.enableLivePreviewPolling = true,
    Uuid uuid = const Uuid(),
  })  : _takesRepository = takesRepository,
        _captureSourceService =
            captureSourceService ?? Win32CaptureSourceService(),
        _webcamService = webcamService ?? WebcamPreviewService(),
        _binaryLocator = binaryLocator ?? const FfmpegBinaryLocator(),
        _recordingService = recordingService ?? FfmpegRecordingService(),
        _hotkeyService = hotkeyService ?? HotkeyService(),
        _audioMeterService = audioMeterService ?? Win32AudioMeterService(),
        _availableSources = initialSources,
        _uuid = uuid {
    if (_availableSources.isNotEmpty) {
      _deviceConfig = _deviceConfig.copyWith(
        selectedSourceId: _availableSources.first.id,
      );
    }
    _audioMeterSub = _audioMeterService.levelsStream.listen((levels) {
      _liveAudioLevels = levels;
      _safeNotify();
    });
  }

  final TakesRepository _takesRepository;
  final Win32CaptureSourceService _captureSourceService;
  final WebcamPreviewService _webcamService;
  final FfmpegBinaryLocator _binaryLocator;
  final FfmpegRecordingService _recordingService;
  final HotkeyService _hotkeyService;
  final Win32AudioMeterService _audioMeterService;
  StreamSubscription<LiveAudioLevels>? _audioMeterSub;
  LiveAudioLevels _liveAudioLevels = LiveAudioLevels.silent;
  final bool enableWindowMinimize;
  final bool enableLivePreviewPolling;
  final Uuid _uuid;

  StudioLayerType _selectedLayer = StudioLayerType.camera;
  CameraLayerConfig _cameraConfig = const CameraLayerConfig();
  SoundLayerConfig _soundConfig = const SoundLayerConfig();
  DeviceLayerConfig _deviceConfig = const DeviceLayerConfig();

  List<CaptureSource> _availableSources = const [];
  List<String> _cameraDevices = const [];
  List<String> _micDevices = const [];
  List<String> _systemAudioDevices = const [];
  FfmpegEnvironment _ffmpegEnv = const FfmpegEnvironment();

  final Map<String, Uint8List> _sourcePreviews = {};
  final ValueNotifier<Uint8List?> liveRecordingCameraFrameNotifier =
      ValueNotifier<Uint8List?>(null);
  bool _isScanningDevices = false;
  bool _isRefreshingPreview = false;
  bool _disposed = false;
  String? _scanFeedback;

  StudioRecordingState _recordingState = StudioRecordingState.idle;
  bool _countdownEnabled = true;
  int _countdownLeft = 3;
  int _elapsedSeconds = 0;

  bool _showTimestampHud = true;
  int _markerCounter = 1;
  List<TimestampMarker> _timestamps = const [];

  bool _shotSavedFeedback = false;
  String? _bannerMessage;
  bool _bannerIsError = false;

  Timer? _countdownTimer;
  Timer? _recordingTimer;
  Timer? _previewPollTimer;

  void Function(TakeRecord take)? onRecordingCompleted;

  // ── Public Getters ─────────────────────────────────────────────────────────

  StudioLayerType get selectedLayer => _selectedLayer;
  CameraLayerConfig get cameraConfig => _cameraConfig;
  SoundLayerConfig get soundConfig => _soundConfig;
  DeviceLayerConfig get deviceConfig => _deviceConfig;

  List<CaptureSource> get availableSources => _availableSources;
  CaptureSource? get activeSource {
    if (_availableSources.isEmpty) return null;
    return _availableSources.firstWhere(
      (s) => s.id == _deviceConfig.selectedSourceId,
      orElse: () => _availableSources.first,
    );
  }

  List<String> get cameraDevices => _cameraDevices;
  List<String> get micDevices => _micDevices;
  List<String> get systemAudioDevices => _systemAudioDevices;
  FfmpegEnvironment get ffmpegEnv => _ffmpegEnv;
  CameraController? get cameraController => _webcamService.controller;
  Uint8List? get liveRecordingCameraFrame =>
      liveRecordingCameraFrameNotifier.value;
  bool get isCameraPreviewReady =>
      _webcamService.isPreviewReady ||
      liveRecordingCameraFrameNotifier.value != null;
  String? get cameraError => _webcamService.lastError;

  Uint8List? get liveScreenPreviewPng {
    final src = activeSource;
    if (src == null) return null;
    return _sourcePreviews[src.id];
  }

  Uint8List? previewForSource(String sourceId) => _sourcePreviews[sourceId];

  bool get isScanningDevices => _isScanningDevices;
  String? get scanFeedback => _scanFeedback;

  StudioRecordingState get recordingState => _recordingState;
  bool get isRecordingOrPaused =>
      _recordingState == StudioRecordingState.recording ||
      _recordingState == StudioRecordingState.paused;
  bool get countdownEnabled => _countdownEnabled;
  int get countdownLeft => _countdownLeft;
  int get elapsedSeconds => _elapsedSeconds;
  String get formattedTimecode => formatHms(_elapsedSeconds);

  bool get showTimestampHud => _showTimestampHud;
  List<TimestampMarker> get timestamps => _timestamps;

  bool get hasMicInput => _soundConfig.enabled && _soundConfig.micDevice.isNotEmpty;
  bool get hasSystemAudioInput =>
      _soundConfig.enabled &&
      _soundConfig.systemAudioMode != SystemAudioMode.off &&
      _soundConfig.systemAudioDevice.isNotEmpty;

  /// Real-time hardware microphone level `[0.0, 1.0]` measured from live PCM
  /// samples (`winmm.dll` waveIn) scaled by the user's Mic Input Gain slider.
  double get micMeterLevel {
    if (!hasMicInput || !_liveAudioLevels.micActive) return 0.0;
    final adjustedDb = (_liveAudioLevels.micDb + _soundConfig.micGainDb).clamp(-60, 0);
    if (_liveAudioLevels.micLevel <= 0.002) return 0.0;
    return ((adjustedDb + 60.0) / 60.0).clamp(0.0, 1.0);
  }

  int get micDbReadout {
    if (!hasMicInput || !_liveAudioLevels.micActive) return -60;
    if (_liveAudioLevels.micDb <= -59) return -60;
    return (_liveAudioLevels.micDb + _soundConfig.micGainDb).clamp(-60, 0);
  }

  List<double> get micSpectrumBands {
    if (!hasMicInput || !_liveAudioLevels.micActive) {
      return const [0, 0, 0, 0, 0, 0];
    }
    final gainFactor = (1.0 + (_soundConfig.micGainDb / 24.0)).clamp(0.25, 1.75);
    return _liveAudioLevels.micBands
        .map((b) => (b * gainFactor).clamp(0.0, 1.0))
        .toList();
  }

  /// Real-time hardware system audio level `[0.0, 1.0]` measured from live
  /// Stereo Mix / loopback PCM samples scaled by the System Mix Level slider.
  double get sysMeterLevel {
    if (!hasSystemAudioInput ||
        !_liveAudioLevels.sysActive ||
        _soundConfig.systemMixLevel == 0) {
      return 0.0;
    }
    final mixScale = _soundConfig.systemMixLevel / 100.0;
    return (_liveAudioLevels.sysLevel * mixScale).clamp(0.0, 1.0);
  }

  int get sysDbReadout {
    if (!hasSystemAudioInput ||
        !_liveAudioLevels.sysActive ||
        _soundConfig.systemMixLevel == 0) {
      return -60;
    }
    if (_liveAudioLevels.sysDb <= -59) return -60;
    final mixAttenDb = ((_soundConfig.systemMixLevel - 100) * 0.4).round();
    return (_liveAudioLevels.sysDb + mixAttenDb).clamp(-60, 0);
  }

  List<double> get sysSpectrumBands {
    if (!hasSystemAudioInput ||
        !_liveAudioLevels.sysActive ||
        _soundConfig.systemMixLevel == 0) {
      return const [0, 0, 0, 0, 0, 0];
    }
    final mixScale = _soundConfig.systemMixLevel / 100.0;
    return _liveAudioLevels.sysBands
        .map((b) => (b * mixScale).clamp(0.0, 1.0))
        .toList();
  }

  bool get shotSavedFeedback => _shotSavedFeedback;
  String? get bannerMessage => _bannerMessage;
  bool get bannerIsError => _bannerIsError;

  // ── Lifecycle ──────────────────────────────────────────────────────────────

  Future<void> initialize() async {
    await rescanDevices(startWebcam: true);
    await _hotkeyService.registerStudioHotkeys(
      onToggleRecord: () => unawaited(toggleRecording()),
      onTogglePause: () => unawaited(togglePauseResume()),
      onAddTimestamp: addTimestampMarker,
    );

    if (enableLivePreviewPolling && !kIsWeb && Platform.isWindows) {
      _previewPollTimer?.cancel();
      _previewPollTimer = Timer.periodic(
        const Duration(milliseconds: 1800),
        (_) => unawaited(_refreshActiveScreenPreview()),
      );
    }
  }

  /// Scans strictly real Windows displays, open windows, webcams, and microphones
  /// attached to this laptop.
  Future<void> rescanDevices({bool startWebcam = false}) async {
    if (_isScanningDevices || _disposed) return;
    _isScanningDevices = true;
    _scanFeedback = 'Memindai layar, jendela, webcam, dan audio perangkat laptop...';
    _safeNotify();

    List<String> mfCams = const [];
    try {
      // Step 1: Enumerate Win32 displays, open windows & winmm audio first
      // (runs off UI thread via Isolate.run, zero webcam driver contention).
      final sources = await _captureSourceService.enumerateSources();
      final winmmAudio = _captureSourceService.enumerateAudioInputDevices();
      if (_disposed) return;

      _availableSources = sources;
      if (_availableSources.isNotEmpty) {
        final stillValid =
            _availableSources.any((s) => s.id == _deviceConfig.selectedSourceId);
        if (!stillValid) {
          _deviceConfig = _deviceConfig.copyWith(
            selectedSourceId: _availableSources.first.id,
          );
        }
      } else {
        _deviceConfig = _deviceConfig.copyWith(selectedSourceId: '');
      }
      _safeNotify();

      // Step 2: Locate FFmpeg & probe DirectShow devices BEFORE touching
      // camera_windows Media Foundation so DirectShow and MF never race on
      // the same Windows laptop webcam driver.
      final env = await _binaryLocator.discover();
      if (_disposed) return;
      _ffmpegEnv = env;

      // Step 3: Enumerate Media Foundation cameras via camera_windows
      // strictly after DirectShow probe has exited.
      mfCams = await _webcamService.enumerateCameraNames();
      if (_disposed) return;

      // Real laptop webcams from FFmpeg dshow + camera_windows, normalized to
      // clean friendly names (strips `<\\?\usb#...>` Media Foundation paths).
      final combinedCams = <String>[];
      for (final raw in [...env.videoDevices, ...mfCams]) {
        final friendly = WebcamPreviewService.normalizeFriendlyName(raw);
        if (friendly.isNotEmpty &&
            !combinedCams.any((c) => c.toLowerCase() == friendly.toLowerCase())) {
          combinedCams.add(friendly);
        }
      }
      _cameraDevices = combinedCams;
      if (_cameraDevices.isNotEmpty) {
        final currentClean =
            WebcamPreviewService.normalizeFriendlyName(_cameraConfig.deviceName);
        final match = _cameraDevices.firstWhere(
          (c) => c.toLowerCase() == currentClean.toLowerCase(),
          orElse: () => _cameraDevices.first,
        );
        _cameraConfig = _cameraConfig.copyWith(deviceName: match);
      } else {
        _cameraConfig = _cameraConfig.copyWith(deviceName: '');
      }

      // Real laptop audio inputs from FFmpeg dshow + Win32 winmm (deduplicating
      // 31-char truncated winmm names when the full DirectShow name is present).
      final combinedAudio = <String>[];
      for (final d in env.audioDevices) {
        final trimmed = d.trim();
        if (trimmed.isNotEmpty && !combinedAudio.contains(trimmed)) {
          combinedAudio.add(trimmed);
        }
      }
      for (final w in winmmAudio) {
        final trimmed = w.trim();
        if (trimmed.isEmpty) continue;
        final lower = trimmed.toLowerCase();
        final alreadyCovered = combinedAudio.any(
          (existing) => existing.toLowerCase().startsWith(lower),
        );
        if (!alreadyCovered) {
          combinedAudio.add(trimmed);
        }
      }
      _micDevices = combinedAudio;
      _systemAudioDevices = combinedAudio;

      if (_micDevices.isNotEmpty) {
        if (!_micDevices.contains(_soundConfig.micDevice)) {
          final preferredMic = _micDevices.firstWhere(
            (d) => d.toLowerCase().contains('mic'),
            orElse: () => _micDevices.first,
          );
          _soundConfig = _soundConfig.copyWith(micDevice: preferredMic);
        }
        final stereoMix = _systemAudioDevices.where(
          (d) =>
              d.toLowerCase().contains('stereo mix') ||
              d.toLowerCase().contains('loopback') ||
              d.toLowerCase().contains('cable'),
        );
        if (stereoMix.isNotEmpty) {
          _soundConfig = _soundConfig.copyWith(systemAudioDevice: stereoMix.first);
        } else if (!_systemAudioDevices.contains(_soundConfig.systemAudioDevice)) {
          _soundConfig = _soundConfig.copyWith(systemAudioDevice: '');
        }
      } else {
        _soundConfig = _soundConfig.copyWith(
          micDevice: '',
          systemAudioDevice: '',
        );
      }

      final encoderNote = env.isAvailable
          ? 'FFmpeg siap (${env.preferredH264Encoder})'
          : 'FFmpeg belum ditemukan di sistem';
      _scanFeedback =
          'Terdeteksi: ${_availableSources.length} layar/jendela, ${_cameraDevices.length} kamera, ${_micDevices.length} audio · $encoderNote';
    } catch (e) {
      _scanFeedback = 'Gagal memindai perangkat laptop: $e';
    } finally {
      _isScanningDevices = false;
      _safeNotify();
    }

    // Step 4: Start screen preview (background isolate), live audio meter
    // (background isolate), and webcam preview AFTER marking scan complete
    // so the UI stays 100% responsive immediately.
    if (!_disposed) {
      unawaited(_refreshActiveScreenPreview());
      unawaited(_syncAudioMeter());
      if (startWebcam &&
          _cameraConfig.enabled &&
          mfCams.isNotEmpty &&
          _recordingState == StudioRecordingState.idle) {
        unawaited(
          _webcamService
              .startPreview(preferredName: _cameraConfig.deviceName)
              .then((_) => _safeNotify()),
        );
      }
    }
  }

  Future<void> _syncAudioMeter() async {
    if (_disposed) return;
    if (!_soundConfig.enabled) {
      await _audioMeterService.stop();
      return;
    }
    await _audioMeterService.start(
      micDeviceName: _soundConfig.micDevice,
      sysDeviceName: _soundConfig.systemAudioMode == SystemAudioMode.off
          ? ''
          : _soundConfig.systemAudioDevice,
    );
  }

  Future<void> _refreshActiveScreenPreview() async {
    final src = activeSource;
    if (_disposed ||
        _isRefreshingPreview ||
        _isScanningDevices ||
        src == null ||
        _recordingState != StudioRecordingState.idle ||
        !_deviceConfig.enabled) {
      return;
    }
    _isRefreshingPreview = true;
    try {
      final bytes = await _captureSourceService.captureSourceSnapshotPng(
        src,
        maxWidth: 640,
        compressionLevel: 1,
      );
      if (bytes != null && !_disposed) {
        _sourcePreviews[src.id] = bytes;
        _safeNotify();
      }
    } finally {
      _isRefreshingPreview = false;
    }
  }

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  // ── Layer & Inspector Controls ─────────────────────────────────────────────

  void selectLayer(StudioLayerType layer) {
    if (_selectedLayer == layer) return;
    _selectedLayer = layer;
    notifyListeners();
  }

  void toggleCameraEnabled(bool enabled) {
    _cameraConfig = _cameraConfig.copyWith(enabled: enabled);
    notifyListeners();
    if (enabled &&
        _cameraDevices.isNotEmpty &&
        _recordingState == StudioRecordingState.idle) {
      unawaited(
        _webcamService
            .startPreview(preferredName: _cameraConfig.deviceName)
            .then((_) => _safeNotify()),
      );
    } else if (!enabled) {
      unawaited(_webcamService.releasePreview().then((_) => _safeNotify()));
    }
  }

  void updateCameraDevice(String deviceName) {
    _cameraConfig = _cameraConfig.copyWith(deviceName: deviceName);
    notifyListeners();
    if (_cameraConfig.enabled && _recordingState == StudioRecordingState.idle) {
      unawaited(
        _webcamService
            .startPreview(preferredName: deviceName)
            .then((_) => _safeNotify()),
      );
    }
  }

  void updateCameraDiameter(int diameterPx) {
    _cameraConfig = _cameraConfig.copyWith(
      diameterPx: diameterPx.clamp(100, 260),
    );
    notifyListeners();
  }

  void updateRingWeight(int weightPx) {
    _cameraConfig = _cameraConfig.copyWith(
      ringWeightPx: weightPx.clamp(0, 6),
    );
    notifyListeners();
  }

  void updateRingSwatch(RingSwatch swatch) {
    _cameraConfig = _cameraConfig.copyWith(ringSwatch: swatch);
    notifyListeners();
  }

  void snapCameraAnchor(CameraAnchor anchor) {
    final (double nx, double ny) = switch (anchor) {
      CameraAnchor.tl => (0.04, 0.06),
      CameraAnchor.tr => (0.96, 0.06),
      CameraAnchor.bl => (0.04, 0.80),
      CameraAnchor.br => (0.96, 0.80),
      CameraAnchor.free => (_cameraConfig.normalizedX, _cameraConfig.normalizedY),
    };
    _cameraConfig = _cameraConfig.copyWith(
      anchor: anchor,
      normalizedX: nx,
      normalizedY: ny,
    );
    notifyListeners();
  }

  void dragCameraToNormalized(double nx, double ny) {
    _cameraConfig = _cameraConfig.copyWith(
      anchor: CameraAnchor.free,
      normalizedX: nx.clamp(0.0, 1.0),
      normalizedY: ny.clamp(0.0, 1.0),
    );
    notifyListeners();
  }

  void toggleCameraMirror(bool mirror) {
    _cameraConfig = _cameraConfig.copyWith(mirror: mirror);
    notifyListeners();
  }

  void toggleCameraSoftBlur(bool blur) {
    _cameraConfig = _cameraConfig.copyWith(softBlur: blur);
    notifyListeners();
  }

  void resetFraming() {
    _cameraConfig = _cameraConfig.copyWith(
      diameterPx: 180,
      ringWeightPx: 3,
      ringSwatch: RingSwatch.amber,
      anchor: CameraAnchor.br,
      normalizedX: 0.96,
      normalizedY: 0.80,
    );
    notifyListeners();
  }

  void toggleSoundEnabled(bool enabled) {
    _soundConfig = _soundConfig.copyWith(enabled: enabled);
    notifyListeners();
    unawaited(_syncAudioMeter());
  }

  void updateMicDevice(String device) {
    _soundConfig = _soundConfig.copyWith(micDevice: device);
    notifyListeners();
    unawaited(_syncAudioMeter());
  }

  void updateMicGain(int gainDb) {
    _soundConfig = _soundConfig.copyWith(micGainDb: gainDb.clamp(-24, 12));
    notifyListeners();
  }

  void updateSystemAudioMode(SystemAudioMode mode) {
    _soundConfig = _soundConfig.copyWith(systemAudioMode: mode);
    notifyListeners();
    unawaited(_syncAudioMeter());
  }

  void updateSystemMixLevel(int level) {
    _soundConfig = _soundConfig.copyWith(systemMixLevel: level.clamp(0, 100));
    notifyListeners();
  }

  void toggleAutoDuck(bool enabled) {
    _soundConfig = _soundConfig.copyWith(autoDuck: enabled);
    notifyListeners();
  }

  void toggleDeviceEnabled(bool enabled) {
    _deviceConfig = _deviceConfig.copyWith(enabled: enabled);
    notifyListeners();
  }

  void selectCaptureSource(String sourceId) {
    _deviceConfig = _deviceConfig.copyWith(selectedSourceId: sourceId);
    notifyListeners();
    unawaited(_refreshActiveScreenPreview());
  }

  void updateCaptureRegion(CaptureRegion region) {
    _deviceConfig = _deviceConfig.copyWith(captureRegion: region);
    notifyListeners();
  }

  void updateResolutionPreset(CaptureResolutionPreset preset) {
    _deviceConfig = _deviceConfig.copyWith(resolutionPreset: preset);
    notifyListeners();
  }

  void updateCornerRadius(int radiusPx) {
    _deviceConfig = _deviceConfig.copyWith(cornerRadiusPx: radiusPx.clamp(0, 32));
    notifyListeners();
  }

  void updateStagePadding(int paddingPx) {
    _deviceConfig = _deviceConfig.copyWith(stagePaddingPx: paddingPx.clamp(0, 48));
    notifyListeners();
  }

  void toggleHighlightCursor(bool enabled) {
    _deviceConfig = _deviceConfig.copyWith(highlightCursorClicks: enabled);
    notifyListeners();
  }

  void toggleSmoothCursor(bool enabled) {
    _deviceConfig = _deviceConfig.copyWith(smoothCursorMotion: enabled);
    notifyListeners();
  }

  void toggleHideNotifications(bool enabled) {
    _deviceConfig = _deviceConfig.copyWith(hideDesktopNotifications: enabled);
    notifyListeners();
  }

  void toggleAutoMinimizeOnRecord(bool enabled) {
    _deviceConfig = _deviceConfig.copyWith(autoMinimizeOnRecord: enabled);
    notifyListeners();
  }

  // ── Timestamps & Snapshots ─────────────────────────────────────────────────

  void toggleTimestampHud(bool show) {
    _showTimestampHud = show;
    notifyListeners();
  }

  void addTimestampMarker() {
    final label = 'Marker ${_markerCounter.toString().padLeft(2, '0')}';
    _markerCounter += 1;
    _timestamps = [
      ..._timestamps,
      TimestampMarker(
        id: _uuid.v4(),
        seconds: _elapsedSeconds,
        label: label,
      ),
    ];
    notifyListeners();
  }

  void removeTimestampMarker(String id) {
    _timestamps = _timestamps.where((m) => m.id != id).toList();
    notifyListeners();
  }

  Future<void> captureSnapshot() async {
    final src = activeSource;
    if (src == null) {
      _setBanner('Belum ada layar/jendela laptop yang dipilih untuk snapshot.', isError: true);
      return;
    }

    _shotSavedFeedback = true;
    notifyListeners();

    try {
      final png = await _captureSourceService.captureSourceSnapshotPng(
        src,
        maxWidth: src.width,
      );
      if (png != null) {
        final dir = await _takesRepository.getSnapshotsDirectory();
        final file = File(
          p.join(dir.path, 'ardi_shot_${DateTime.now().millisecondsSinceEpoch}.png'),
        );
        await file.writeAsBytes(png, flush: true);
        _setBanner('Snapshot tersimpan: ${p.basename(file.path)}', isError: false);
      } else {
        _setBanner('Gagal mengambil frame layar dari Windows GDI.', isError: true);
      }
    } catch (e) {
      _setBanner('Gagal menyimpan snapshot: $e', isError: true);
    }

    Future<void>.delayed(const Duration(milliseconds: 1200), () {
      _shotSavedFeedback = false;
      _safeNotify();
    });
  }

  // ── Recording State Machine ────────────────────────────────────────────────

  void toggleCountdownEnabled() {
    if (_recordingState != StudioRecordingState.idle) return;
    _countdownEnabled = !_countdownEnabled;
    notifyListeners();
  }

  Future<void> toggleRecording() async {
    if (_recordingState == StudioRecordingState.idle) {
      _bannerMessage = null;
      if (activeSource == null && _ffmpegEnv.isAvailable) {
        _setBanner(
          'Tidak ada sumber layar laptop yang terdeteksi. Klik Sources → Rescan Devices.',
          isError: true,
        );
        return;
      }
      if (_countdownEnabled) {
        _startCountdown();
      } else {
        await _beginRecordingNow();
      }
    } else if (_recordingState == StudioRecordingState.countdown) {
      _cancelCountdown();
    } else if (_recordingState == StudioRecordingState.recording ||
        _recordingState == StudioRecordingState.paused) {
      await stopRecording();
    }
  }

  void _startCountdown() {
    _recordingState = StudioRecordingState.countdown;
    _countdownLeft = 3;
    notifyListeners();

    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      _countdownLeft -= 1;
      if (_countdownLeft > 0) {
        notifyListeners();
      } else {
        timer.cancel();
        unawaited(_beginRecordingNow());
      }
    });
  }

  void _cancelCountdown() {
    _countdownTimer?.cancel();
    _recordingState = StudioRecordingState.idle;
    _countdownLeft = 3;
    notifyListeners();
  }

  Future<void> _beginRecordingNow() async {
    _countdownTimer?.cancel();
    _elapsedSeconds = 0;

    // Release camera_windows handle only when FFmpeg DirectShow is about to
    // open the webcam; FFmpeg immediately streams live MJPEG frames back via
    // `onLiveCameraFrame` so the Camera Circle stays ON throughout recording.
    final src = activeSource;
    if (_ffmpegEnv.isAvailable && src != null) {
      if (_cameraConfig.enabled) {
        await _webcamService.releasePreview();
      }
      try {
        final rawDir = await _takesRepository.getRawDirectory();
        await _recordingService.startSession(
          environment: _ffmpegEnv,
          rawOutputRoot: rawDir,
          sessionId: DateTime.now().millisecondsSinceEpoch.toString(),
          source: src,
          deviceConfig: _deviceConfig,
          cameraConfig: _cameraConfig,
          soundConfig: _soundConfig,
          onLiveCameraFrame: (Uint8List jpeg) {
            if (_disposed) return;
            // Repaint ONLY the 180×180 camera circle instead of rebuilding
            // the entire RecordingStudioView 15×/sec.
            liveRecordingCameraFrameNotifier.value = jpeg;
          },
        );
      } catch (e) {
        _recordingState = StudioRecordingState.idle;
        liveRecordingCameraFrameNotifier.value = null;
        _setBanner('Gagal memulai rekaman FFmpeg: $e', isError: true);
        if (_cameraConfig.enabled && _cameraDevices.isNotEmpty) {
          unawaited(
            _webcamService
                .startPreview(preferredName: _cameraConfig.deviceName)
                .then((_) => _safeNotify()),
          );
        }
        _safeNotify();
        return;
      }
    } else if (!_ffmpegEnv.isAvailable) {
      _setBanner(
        'FFmpeg belum ditemukan — jalankan Ardi Studio dari paket Portable ZIP agar video direkam langsung dari layar & webcam laptop.',
        isError: true,
      );
    }

    _recordingState = StudioRecordingState.recording;
    notifyListeners();

    if (enableWindowMinimize &&
        _deviceConfig.autoMinimizeOnRecord &&
        !kIsWeb &&
        Platform.isWindows) {
      try {
        await windowManager.minimize();
      } catch (_) {}
    }

    _startRecordingClock();
  }

  void _startRecordingClock() {
    _recordingTimer?.cancel();
    _recordingTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      _elapsedSeconds += 1;
      notifyListeners();
    });
  }

  Future<void> togglePauseResume() async {
    if (_recordingState == StudioRecordingState.recording) {
      _recordingTimer?.cancel();
      _recordingState = StudioRecordingState.paused;
      notifyListeners();
      if (_recordingService.isProcessRunning) {
        await _recordingService.pauseSession();
      }
      // Keep camera visually ON while paused by re-attaching live webcam preview
      if (_cameraConfig.enabled && _cameraDevices.isNotEmpty) {
        unawaited(
          _webcamService
              .startPreview(preferredName: _cameraConfig.deviceName)
              .then((_) => _safeNotify()),
        );
      }
    } else if (_recordingState == StudioRecordingState.paused) {
      if (_ffmpegEnv.isAvailable) {
        if (_cameraConfig.enabled) {
          await _webcamService.releasePreview();
        }
        try {
          await _recordingService.resumeSession();
        } catch (e) {
          _setBanner('Gagal melanjutkan segmen rekaman: $e', isError: true);
          notifyListeners();
          return;
        }
      }
      _recordingState = StudioRecordingState.recording;
      notifyListeners();
      _startRecordingClock();
    }
  }

  Future<void> stopRecording() async {
    _countdownTimer?.cancel();
    _recordingTimer?.cancel();
    final capturedSeconds = _elapsedSeconds;

    _recordingState = StudioRecordingState.finalizing;
    notifyListeners();

    if (enableWindowMinimize && !kIsWeb && Platform.isWindows) {
      try {
        if (await windowManager.isMinimized()) {
          await windowManager.restore();
        }
        await windowManager.focus();
      } catch (_) {}
    }

    TakeRecord? createdTake;
    if (_ffmpegEnv.isAvailable && _recordingService.hasActiveSession) {
      try {
        final rawDir = await _takesRepository.getRawDirectory();
        final takeCode = _takesRepository.nextTakeCode();
        final stem =
            'ardi_${takeCode.toLowerCase().replaceAll(' ', '_')}_${DateTime.now().millisecondsSinceEpoch}';
        final result = await _recordingService.stopAndFinalize(
          rawOutputRoot: rawDir,
          takeFileStem: stem,
          elapsedSeconds: capturedSeconds,
        );

        createdTake = TakeRecord(
          id: _uuid.v4(),
          takeCode: takeCode,
          title: 'Studio Recording — $takeCode',
          createdAt: DateTime.now(),
          rawVideoPath: result.rawVideoPath,
          thumbnailPath: result.thumbnailPath,
          durationSeconds: result.durationSeconds,
          trimStartSeconds: 0,
          trimEndSeconds: result.durationSeconds,
          width: result.width,
          height: result.height,
          fps: result.fps,
          fileSizeBytes: result.fileSizeBytes,
          status: TakeStatus.draft,
          timestamps: List.unmodifiable(_timestamps),
        );

        await _takesRepository.addTake(createdTake);
        _setBanner(
          'Rekaman selesai & disimpan sebagai ${createdTake.takeCode}. Membuka Preview & Export...',
          isError: false,
        );
      } catch (e) {
        _setBanner('Gagal menyelesaikan rekaman: $e', isError: true);
      }
    }

    _recordingState = StudioRecordingState.idle;
    notifyListeners();

    // Re-attach live webcam preview seamlessly (clear piped frame only after
    // camera_windows is ready so the Camera Circle never flashes blank).
    if (_cameraConfig.enabled && _cameraDevices.isNotEmpty) {
      unawaited(
        _webcamService
            .startPreview(preferredName: _cameraConfig.deviceName)
            .then((_) {
          liveRecordingCameraFrameNotifier.value = null;
          _safeNotify();
        }),
      );
    } else {
      liveRecordingCameraFrameNotifier.value = null;
    }

    if (createdTake != null) {
      onRecordingCompleted?.call(createdTake);
    }
  }

  void _setBanner(String message, {required bool isError}) {
    _bannerMessage = message;
    _bannerIsError = isError;
    notifyListeners();
  }

  void clearBanner() {
    _bannerMessage = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _countdownTimer?.cancel();
    _recordingTimer?.cancel();
    _previewPollTimer?.cancel();
    unawaited(_audioMeterSub?.cancel());
    unawaited(_audioMeterService.dispose());
    unawaited(_recordingService.dispose());
    unawaited(_webcamService.releasePreview());
    unawaited(_hotkeyService.dispose());
    liveRecordingCameraFrameNotifier.dispose();
    super.dispose();
  }
}
