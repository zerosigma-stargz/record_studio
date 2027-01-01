import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';

/// Manages the native Windows laptop webcam preview lifecycle via `camera` + `camera_windows`.
/// Returns strictly real cameras detected on the device (never fake/mockup entries)
/// and releases the camera lock cleanly before FFmpeg opens `dshow`.
class WebcamPreviewService {
  WebcamPreviewService({this.enableNativeCamera = true});

  final bool enableNativeCamera;

  List<CameraDescription> _cameras = const [];
  CameraController? _controller;
  String? _activeDeviceName;
  String? _lastError;
  bool _isStarting = false;

  List<CameraDescription> get cameras => _cameras;
  CameraController? get controller => _controller;
  String? get activeDeviceName => _activeDeviceName;
  String? get lastError => _lastError;
  bool get isPreviewReady =>
      _controller != null && _controller!.value.isInitialized;

  /// Strips Windows Media Foundation symbolic link suffixes such as
  /// `Integrated Webcam <\\?\usb#vid_0c45&pid_671e&...>` into the clean
  /// friendly name `Integrated Webcam` so UI dropdowns and FFmpeg `dshow`
  /// always agree on the exact same camera name.
  static String normalizeFriendlyName(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    final linkIdx = trimmed.indexOf(' <');
    if (linkIdx > 0) {
      return trimmed.substring(0, linkIdx).trim();
    }
    return trimmed;
  }

  Future<List<String>> enumerateCameraNames() async {
    if (!enableNativeCamera || kIsWeb || !Platform.isWindows) {
      return const [];
    }
    try {
      _cameras = await availableCameras().timeout(const Duration(seconds: 6));
      final names = <String>[];
      for (final c in _cameras) {
        final friendly = normalizeFriendlyName(c.name);
        if (friendly.isNotEmpty &&
            !names.any((n) => n.toLowerCase() == friendly.toLowerCase())) {
          names.add(friendly);
        }
      }
      return names;
    } catch (e) {
      _lastError = e.toString();
      return const [];
    }
  }

  Future<bool> startPreview({String? preferredName}) async {
    if (!enableNativeCamera || kIsWeb || !Platform.isWindows || _isStarting) {
      return false;
    }

    _isStarting = true;
    try {
      if (_cameras.isEmpty) {
        _cameras = await availableCameras().timeout(const Duration(seconds: 6));
      }
      if (_cameras.isEmpty) {
        _lastError = 'Tidak ada kamera terdeteksi pada perangkat laptop.';
        return false;
      }

      final cleanPreferred =
          preferredName != null ? normalizeFriendlyName(preferredName) : '';
      final target = cleanPreferred.isNotEmpty
          ? _cameras.firstWhere(
              (c) {
                final friendly = normalizeFriendlyName(c.name).toLowerCase();
                final needle = cleanPreferred.toLowerCase();
                return friendly == needle ||
                    friendly.contains(needle) ||
                    needle.contains(friendly);
              },
              orElse: () => _cameras.first,
            )
          : _cameras.first;

      if (_controller != null &&
          _activeDeviceName == target.name &&
          _controller!.value.isInitialized) {
        return true;
      }

      await releasePreview();

      // Prefer ResolutionPreset.medium (full wide sensor FOV ~640x480 / 640x360)
      // so head and shoulders frame naturally without zoomed-in 320x240 cropping.
      CameraController? initialized;
      for (final preset in const [
        ResolutionPreset.medium,
        ResolutionPreset.high,
        ResolutionPreset.low,
      ]) {
        final candidate = CameraController(
          target,
          preset,
          enableAudio: false,
        );
        try {
          await candidate.initialize().timeout(const Duration(seconds: 6));
          initialized = candidate;
          break;
        } catch (e) {
          _lastError = e.toString();
          try {
            await candidate.dispose();
          } catch (_) {}
        }
      }

      if (initialized == null) {
        return false;
      }

      _controller = initialized;
      _activeDeviceName = target.name;
      _lastError = null;
      return true;
    } catch (e) {
      _lastError = e.toString();
      await releasePreview();
      return false;
    } finally {
      _isStarting = false;
    }
  }

  /// Releases the Windows camera lock so FFmpeg can capture `dshow` exclusively.
  Future<void> releasePreview() async {
    final ctrl = _controller;
    _controller = null;
    _activeDeviceName = null;
    if (ctrl != null) {
      try {
        await ctrl.dispose();
      } catch (_) {}
    }
  }
}
