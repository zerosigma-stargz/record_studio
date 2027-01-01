import 'dart:math' as math;

import '../../domain/models/capture_source.dart';
import '../../domain/models/export_settings.dart';
import '../../domain/models/studio_config.dart';

/// Pure, deterministic FFmpeg argument builder & telemetry parser for:
/// 1. Live Windows screen/window + webcam Camera Circle + mic/system audio capture
/// 2. Lossless MKV segment concatenation (Pause/Resume)
/// 3. Post-recording trim, 16:9 / 9:16 Reels framing, -14 LUFS, WAV stems & HW/CPU export
class FfmpegCommandBuilder {
  const FfmpegCommandBuilder();

  /// Computes the target (x, y, diameter) of the Camera Circle in output pixels.
  ({int x, int y, int diameter}) computeCameraOverlayGeometry({
    required CameraLayerConfig camera,
    required int canvasWidth,
    required int canvasHeight,
  }) {
    // Scale diameter proportionally to canvas height (reference stage height = 720px).
    final rawDiameter =
        (camera.diameterPx * (canvasHeight / 720.0)).round().clamp(64, 420);
    // Keep even dimensions for YUV420p compatibility.
    final diameter = rawDiameter.isEven ? rawDiameter : rawDiameter + 1;
    final margin = math.max(16, (canvasWidth * 0.02).round());

    int x;
    int y;
    switch (camera.anchor) {
      case CameraAnchor.tl:
        x = margin;
        y = margin;
      case CameraAnchor.tr:
        x = canvasWidth - diameter - margin;
        y = margin;
      case CameraAnchor.bl:
        x = margin;
        y = canvasHeight - diameter - margin;
      case CameraAnchor.br:
        x = canvasWidth - diameter - margin;
        y = canvasHeight - diameter - margin;
      case CameraAnchor.free:
        x = (camera.normalizedX * (canvasWidth - diameter))
            .round()
            .clamp(0, math.max(0, canvasWidth - diameter));
        y = (camera.normalizedY * (canvasHeight - diameter))
            .round()
            .clamp(0, math.max(0, canvasHeight - diameter));
    }

    return (x: x, y: y, diameter: diameter);
  }

  /// Builds FFmpeg CLI arguments for a live crash-safe `.mkv` recording segment.
  List<String> buildRecordingSegmentArgs({
    required CaptureSource source,
    required DeviceLayerConfig deviceConfig,
    required CameraLayerConfig cameraConfig,
    required SoundLayerConfig soundConfig,
    required String outputPath,
    required String preferredEncoder,
    String? cameraMaskPngPath,
    String? cameraRingPngPath,
    bool hasWebcamInput = true,
    bool hasMicInput = true,
    bool hasSystemAudioInput = false,
    bool emitLiveCameraPreviewPipe = false,
  }) {
    final preset = deviceConfig.resolutionPreset;
    final outW = preset.width;
    final outH = preset.height;
    final fps = preset.fps;

    final args = <String>[
      '-hide_banner',
      '-y',
    ];

    var nextInputIndex = 0;

    // Input 0: Windows screen or specific window via gdigrab
    final screenIdx = nextInputIndex++;
    args.addAll([
      '-f',
      'gdigrab',
      '-framerate',
      '$fps',
      '-draw_mouse',
      '1',
    ]);

    if (source.category == CaptureSourceCategory.window &&
        source.windowTitle != null &&
        source.windowTitle!.isNotEmpty) {
      args.addAll(['-i', 'title=${source.windowTitle}']);
    } else {
      if (source.width > 0 && source.height > 0) {
        args.addAll([
          '-offset_x',
          '${source.offsetX}',
          '-offset_y',
          '${source.offsetY}',
          '-video_size',
          '${source.width}x${source.height}',
        ]);
      }
      args.addAll(['-i', 'desktop']);
    }

    // Optional Input: Webcam via DirectShow
    int? camIdx;
    int? maskIdx;
    int? ringIdx;
    if (cameraConfig.enabled &&
        hasWebcamInput &&
        cameraConfig.deviceName.isNotEmpty) {
      camIdx = nextInputIndex++;
      args.addAll([
        '-f',
        'dshow',
        '-rtbufsize',
        '100M',
        '-framerate',
        '$fps',
        '-i',
        'video=${cameraConfig.deviceName}',
      ]);

      if (cameraMaskPngPath != null) {
        maskIdx = nextInputIndex++;
        args.addAll(['-i', cameraMaskPngPath]);
      }
      if (cameraRingPngPath != null && cameraConfig.ringWeightPx > 0) {
        ringIdx = nextInputIndex++;
        args.addAll(['-i', cameraRingPngPath]);
      }
    }

    // Optional Inputs: Microphone and System Audio via DirectShow
    int? micIdx;
    int? sysIdx;
    if (soundConfig.enabled && hasMicInput && soundConfig.micDevice.isNotEmpty) {
      micIdx = nextInputIndex++;
      args.addAll([
        '-f',
        'dshow',
        '-rtbufsize',
        '50M',
        '-i',
        'audio=${soundConfig.micDevice}',
      ]);
    }
    if (soundConfig.enabled &&
        hasSystemAudioInput &&
        soundConfig.systemAudioMode != SystemAudioMode.off &&
        soundConfig.systemAudioDevice.isNotEmpty) {
      sysIdx = nextInputIndex++;
      args.addAll([
        '-f',
        'dshow',
        '-rtbufsize',
        '50M',
        '-i',
        'audio=${soundConfig.systemAudioDevice}',
      ]);
    }

    // Build filter_complex for video & audio
    final filters = <String>[];

    // Base screen scaling with PTS reset to 0s so gdigrab (Unix epoch clock),
    // dshow (system uptime clock), and static overlay PNGs stay in lockstep.
    filters.add(
      '[$screenIdx:v]setpts=PTS-STARTPTS,fps=$fps,'
      'scale=$outW:$outH:force_original_aspect_ratio=decrease,'
      'pad=$outW:$outH:(ow-iw)/2:(oh-ih)/2:color=#120D0B,setsar=1[base_v]',
    );

    var currentVideoLabel = 'base_v';

    if (camIdx != null) {
      final geom = computeCameraOverlayGeometry(
        camera: cameraConfig,
        canvasWidth: outW,
        canvasHeight: outH,
      );
      final d = geom.diameter;
      final flip = cameraConfig.mirror ? ',hflip' : '';

      // Center-crop webcam into square D×D with normalized PTS.
      // When [emitLiveCameraPreviewPipe] is true, split a lightweight 12 fps
      // MJPEG stream to stdout (`pipe:1`) so the UI Camera Circle stays LIVE
      // throughout recording without fighting FFmpeg for the webcam device lock.
      if (emitLiveCameraPreviewPipe) {
        filters.add(
          '[$camIdx:v]setpts=PTS-STARTPTS,fps=$fps,'
          'scale=$d:$d:force_original_aspect_ratio=increase,'
          'crop=$d:$d$flip,format=rgba,split=2[cam_sq][cam_prev_in]',
        );
        filters.add('[cam_prev_in]fps=12,format=yuvj420p[cam_prev]');
      } else {
        filters.add(
          '[$camIdx:v]setpts=PTS-STARTPTS,fps=$fps,'
          'scale=$d:$d:force_original_aspect_ratio=increase,'
          'crop=$d:$d$flip,format=rgba[cam_sq]',
        );
      }

      if (maskIdx != null) {
        // Loop single static mask frame inside filter graph at exact $fps
        // so alphamerge stays synced with live webcam frames indefinitely.
        filters.add(
          '[$maskIdx:v]scale=$d:$d,format=gray,loop=-1:1:0,setpts=N/$fps/TB[cam_mask]',
        );
        filters.add('[cam_sq][cam_mask]alphamerge[cam_circle]');
      } else {
        filters.add('[cam_sq]copy[cam_circle]');
      }

      // Composite ring onto small D×D camera circle FIRST (much faster than
      // running a second full-canvas overlay pass), then single YUV420 overlay.
      var camOverlayInput = 'cam_circle';
      if (ringIdx != null) {
        filters.add('[$ringIdx:v]scale=$d:$d,format=rgba[cam_ring]');
        filters.add(
          '[cam_circle][cam_ring]overlay=0:0:eof_action=repeat[cam_framed]',
        );
        camOverlayInput = 'cam_framed';
      }

      filters.add(
        '[$currentVideoLabel][$camOverlayInput]overlay=${geom.x}:${geom.y}:'
        'eof_action=pass:format=yuv420[v_with_cam]',
      );
      currentVideoLabel = 'v_with_cam';
    }

    // Audio filter graph (reset PTS to 0s to align with video streams)
    String? finalAudioLabel;
    if (micIdx != null && sysIdx != null) {
      final sysVol = (soundConfig.systemMixLevel / 100.0).toStringAsFixed(2);
      filters.add('[$micIdx:a]asetpts=PTS-STARTPTS,volume=${soundConfig.micGainDb}dB[mic_a]');
      filters.add('[$sysIdx:a]asetpts=PTS-STARTPTS,volume=$sysVol[sys_a]');
      if (soundConfig.autoDuck) {
        filters.add('[mic_a]asplit=2[mic_mix][mic_sc]');
        filters.add(
          '[sys_a][mic_sc]sidechaincompress=threshold=0.04:ratio=4:attack=20:release=250[sys_ducked]',
        );
        filters.add(
          '[mic_mix][sys_ducked]amix=inputs=2:duration=longest:dropout_transition=2[out_a]',
        );
      } else {
        filters.add(
          '[mic_a][sys_a]amix=inputs=2:duration=longest:dropout_transition=2[out_a]',
        );
      }
      finalAudioLabel = 'out_a';
    } else if (micIdx != null) {
      filters.add('[$micIdx:a]asetpts=PTS-STARTPTS,volume=${soundConfig.micGainDb}dB[out_a]');
      finalAudioLabel = 'out_a';
    } else if (sysIdx != null) {
      final sysVol = (soundConfig.systemMixLevel / 100.0).toStringAsFixed(2);
      filters.add('[$sysIdx:a]asetpts=PTS-STARTPTS,volume=$sysVol[out_a]');
      finalAudioLabel = 'out_a';
    }

    args.addAll(['-filter_complex', filters.join(';')]);
    args.addAll(['-map', '[$currentVideoLabel]']);
    if (finalAudioLabel != null) {
      args.addAll(['-map', '[$finalAudioLabel]']);
    }

    // Fast live capture encoding (low CPU overhead)
    args.addAll(_videoEncoderArgs(
      preferredEncoder: preferredEncoder,
      fastMode: true,
      container: ExportContainerFormat.mkv,
    ));

    if (finalAudioLabel != null) {
      args.addAll(['-c:a', 'aac', '-b:a', '160k', '-ar', '44100']);
    }

    args.addAll(['-pix_fmt', 'yuv420p', outputPath]);

    if (emitLiveCameraPreviewPipe && camIdx != null) {
      args.addAll([
        '-map',
        '[cam_prev]',
        '-c:v',
        'mjpeg',
        '-q:v',
        '6',
        '-f',
        'mjpeg',
        'pipe:1',
      ]);
    }

    return args;
  }

  /// Builds FFmpeg CLI arguments to losslessly concatenate pause/resume `.mkv` segments.
  List<String> buildConcatArgs({
    required String concatListFilePath,
    required String outputPath,
  }) {
    return [
      '-hide_banner',
      '-y',
      '-f',
      'concat',
      '-safe',
      '0',
      '-i',
      concatListFilePath,
      '-c',
      'copy',
      outputPath,
    ];
  }

  /// Builds FFmpeg CLI arguments for Post-Recording Trim & Render Export.
  List<String> buildExportArgs({
    required String inputPath,
    required String outputPath,
    required ExportSettings settings,
    required String preferredEncoder,
    bool hasAudioStream = true,
  }) {
    final res = settings.resolution;
    final args = <String>[
      '-hide_banner',
      '-y',
      '-progress',
      'pipe:1',
      '-nostats',
      '-ss',
      '${settings.trimStartSeconds}',
      '-i',
      inputPath,
      '-t',
      '${settings.trimmedDurationSeconds}',
    ];

    // Video filter for target resolution or vertical 9:16 Reels framing
    if (res.isVertical) {
      // Create a smooth dark studio backdrop + centered crisp 16:9 content for Reels 9:16
      final vf =
          'split=2[bg][fg];'
          '[bg]scale=${res.width}:${res.height}:force_original_aspect_ratio=increase,'
          'crop=${res.width}:${res.height},boxblur=24:4,eq=brightness=-0.18[bg_blur];'
          '[fg]scale=${res.width}:-2:force_original_aspect_ratio=decrease[fg_scaled];'
          '[bg_blur][fg_scaled]overlay=(W-w)/2:(H-h)/2,fps=${res.fps},format=yuv420p';
      args.addAll(['-vf', vf]);
    } else {
      final vf =
          'scale=${res.width}:${res.height}:force_original_aspect_ratio=decrease,'
          'pad=${res.width}:${res.height}:(ow-iw)/2:(oh-ih)/2:color=#120D0B,'
          'fps=${res.fps},format=yuv420p';
      args.addAll(['-vf', vf]);
    }

    args.addAll(_videoEncoderArgs(
      preferredEncoder: preferredEncoder,
      fastMode: settings.fastMode,
      container: settings.container,
    ));

    if (hasAudioStream) {
      if (settings.normalizeLufs) {
        args.addAll(['-af', 'loudnorm=I=-14:TP=-1.5:LRA=11']);
      }
      if (settings.container == ExportContainerFormat.webm) {
        args.addAll(['-c:a', 'libopus', '-b:a', '128k']);
      } else {
        args.addAll(['-c:a', 'aac', '-b:a', '192k', '-ar', '48000']);
      }
    }

    if (settings.container == ExportContainerFormat.mp4) {
      args.addAll(['-movflags', '+faststart']);
    }

    args.add(outputPath);
    return args;
  }

  /// Extracts a trimmed WAV audio stem from the recording.
  List<String> buildAudioStemExtractArgs({
    required String inputPath,
    required String outputWavPath,
    required int trimStartSeconds,
    required int durationSeconds,
    bool normalizeLufs = false,
  }) {
    final args = <String>[
      '-hide_banner',
      '-y',
      '-ss',
      '$trimStartSeconds',
      '-i',
      inputPath,
      '-t',
      '$durationSeconds',
      '-vn',
    ];
    if (normalizeLufs) {
      args.addAll(['-af', 'loudnorm=I=-14:TP=-1.5:LRA=11']);
    }
    args.addAll(['-c:a', 'pcm_s16le', '-ar', '48000', outputWavPath]);
    return args;
  }

  /// Extracts a single JPEG preview thumbnail from a video file.
  List<String> buildThumbnailArgs({
    required String inputPath,
    required String outputImagePath,
    int atSecond = 1,
  }) {
    return [
      '-hide_banner',
      '-y',
      '-ss',
      '$atSecond',
      '-i',
      inputPath,
      '-frames:v',
      '1',
      '-vf',
      'scale=640:-2',
      '-q:v',
      '3',
      outputImagePath,
    ];
  }

  /// Extracts evenly spaced lightweight JPEG frames along the video timeline
  /// so the interactive scrubber lane displays visual scene thumbnails.
  List<String> buildFilmstripArgs({
    required String inputPath,
    required String outputPattern,
    required double durationSeconds,
    int frameCount = 8,
  }) {
    final safeDur = durationSeconds < 1.0 ? 1.0 : durationSeconds;
    final fpsRate = (frameCount / safeDur).clamp(0.05, 8.0).toStringAsFixed(4);
    return [
      '-hide_banner',
      '-v',
      'error',
      '-y',
      '-i',
      inputPath,
      '-vf',
      'fps=$fpsRate,scale=160:-2',
      '-frames:v',
      '$frameCount',
      '-q:v',
      '6',
      outputPattern,
    ];
  }

  List<String> _videoEncoderArgs({
    required String preferredEncoder,
    required bool fastMode,
    required ExportContainerFormat container,
  }) {
    if (container == ExportContainerFormat.webm) {
      return [
        '-c:v',
        'libvpx',
        '-b:v',
        fastMode ? '2M' : '3.5M',
        '-deadline',
        fastMode ? 'realtime' : 'good',
        '-cpu-used',
        fastMode ? '6' : '2',
      ];
    }

    if (fastMode) {
      switch (preferredEncoder) {
        case 'h264_nvenc':
          return ['-c:v', 'h264_nvenc', '-preset', 'p4', '-cq', '23'];
        case 'h264_qsv':
          return ['-c:v', 'h264_qsv', '-preset', 'veryfast', '-global_quality', '23'];
        case 'h264_amf':
          return ['-c:v', 'h264_amf', '-quality', 'speed', '-rc', 'cqp', '-qp_i', '22', '-qp_p', '22'];
        default:
          return ['-c:v', 'libx264', '-preset', 'veryfast', '-crf', '22'];
      }
    }

    return ['-c:v', 'libx264', '-preset', 'medium', '-crf', '18'];
  }

  /// Parses key-value lines emitted by FFmpeg `-progress pipe:1` into a [RenderProgress].
  RenderProgress parseProgressBlock({
    required Map<String, String> kv,
    required int totalFrames,
    required int targetDurationSeconds,
    required ExportSettings settings,
  }) {
    final frame = int.tryParse(kv['frame'] ?? '') ?? 0;
    final outTimeUs = int.tryParse(kv['out_time_us'] ?? '') ?? 0;
    final speedRaw = (kv['speed'] ?? '').replaceAll('x', '').trim();
    final speed = double.tryParse(speedRaw) ?? 0.0;
    final progressFlag = kv['progress'] ?? '';

    double ratio = 0;
    if (targetDurationSeconds > 0 && outTimeUs > 0) {
      ratio = (outTimeUs / 1000000.0) / targetDurationSeconds;
    } else if (totalFrames > 0 && frame > 0) {
      ratio = frame / totalFrames;
    }
    if (progressFlag == 'end') ratio = 1.0;

    final pct = (ratio * 100).round().clamp(0, 100);
    int? etaSec;
    if (speed > 0.05 && targetDurationSeconds > 0) {
      final doneSec = outTimeUs / 1000000.0;
      final remainingMedia = math.max(0.0, targetDurationSeconds - doneSec);
      etaSec = (remainingMedia / speed).ceil();
    }

    String stage;
    if (pct < 12) {
      stage = 'Inisialisasi FFmpeg & baca layer...';
    } else if (pct < 82) {
      stage = settings.fastMode
          ? 'Hardware / Fast Preset (${settings.resolution.shortLabel})...'
          : 'Encoding CPU (${settings.resolution.shortLabel})...';
    } else if (pct < 96) {
      if (settings.normalizeLufs) {
        stage = 'Normalizing audio (-14 LUFS)...';
      } else if (settings.includeAudioStems) {
        stage = 'Extracting audio stems (WAV)...';
      } else {
        stage = 'Muxing audio & video (${settings.container.shortTag})...';
      }
    } else {
      stage = 'Menyimpan ke Takes Library...';
    }

    return RenderProgress(
      status: progressFlag == 'end'
          ? RenderStatus.completed
          : RenderStatus.rendering,
      percent: pct,
      currentFrame: math.min(frame, totalFrames),
      totalFrames: totalFrames,
      speedMultiplier: speed,
      etaSeconds: etaSec,
      stageLabel: progressFlag == 'end' ? 'Export Selesai' : stage,
    );
  }
}
