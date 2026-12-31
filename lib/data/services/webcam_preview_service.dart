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

  Future<List<String>> enumerateCameraNames() async {
    if (!enableNativeCamera || kIsWeb || !Platform.isWindows) {
      return const [];
    }
    try {
      _cameras = await availableCameras().timeout(const Duration(seconds: 6));
      return _cameras.map((c) => c.name).toList();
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

      final target = (preferredName != null && preferredName.isNotEmpty)
          ? _cameras.firstWhere(
              (c) => c.name.toLowerCase().contains(preferredName.toLowerCase()),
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
