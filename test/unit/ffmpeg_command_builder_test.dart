import 'package:ardi_studio/data/services/ffmpeg_binary_locator.dart';
import 'package:ardi_studio/data/services/ffmpeg_command_builder.dart';
import 'package:ardi_studio/domain/models/capture_source.dart';
import 'package:ardi_studio/domain/models/export_settings.dart';
import 'package:ardi_studio/domain/models/studio_config.dart';
import 'package:test/test.dart';

void main() {
  const builder = FfmpegCommandBuilder();

  group('FfmpegCommandBuilder - Recording', () {
    const primaryDisplay = CaptureSource(
      id: 'display-primary',
      name: 'Laptop Screen (Built-in)',
      subtitle: 'Built-in display',
      category: CaptureSourceCategory.display,
      tag: 'LAPTOP 01',
      width: 1366,
      height: 768,
      offsetX: 0,
      offsetY: 0,
      isPrimary: true,
    );

    const browserWindow = CaptureSource(
      id: 'window-1',
      name: 'Google Chrome',
      subtitle: 'Single window',
      category: CaptureSourceCategory.window,
      tag: 'WINDOW 01',
      width: 1280,
      height: 720,
      windowTitle: 'Google Chrome',
    );

    test('builds gdigrab desktop + dshow webcam + circular mask + auto-duck audio args', () {
      final args = builder.buildRecordingSegmentArgs(
        source: primaryDisplay,
        deviceConfig: const DeviceLayerConfig(
          resolutionPreset: CaptureResolutionPreset.hd720,
        ),
        cameraConfig: const CameraLayerConfig(
          enabled: true,
          deviceName: 'Integrated Webcam',
          diameterPx: 180,
          ringWeightPx: 3,
          mirror: true,
          anchor: CameraAnchor.br,
        ),
        soundConfig: const SoundLayerConfig(
          enabled: true,
          micDevice: 'Microphone (Realtek(R) Audio)',
          micGainDb: 3,
          systemAudioMode: SystemAudioMode.all,
          systemAudioDevice: 'Stereo Mix (Realtek(R) Audio)',
          systemMixLevel: 65,
          autoDuck: true,
        ),
        outputPath: r'C:\temp\seg_000.mkv',
        preferredEncoder: 'h264_nvenc',
        cameraMaskPngPath: r'C:\temp\camera_mask.png',
        cameraRingPngPath: r'C:\temp\camera_ring.png',
        hasWebcamInput: true,
        hasMicInput: true,
        hasSystemAudioInput: true,
      );

      final joined = args.join(' ');
      expect(args, contains('-stdin'));
      expect(args.indexOf('dshow'), lessThan(args.indexOf('gdigrab')));
      expect(joined, contains('-f gdigrab'));
      expect(joined, contains('-i desktop'));
      expect(joined, contains('-framerate 30'));
      expect(joined, contains('-vcodec mjpeg'));
      expect(joined, contains('-rtbufsize 200M'));
      expect(joined, contains('-video_size 640x480'));
      expect(joined, contains('-audio_buffer_size 50'));
      expect(joined, contains('-i video=Integrated Webcam'));
      expect(joined, contains('-i audio=Microphone (Realtek(R) Audio)'));
      expect(joined, contains('-i audio=Stereo Mix (Realtek(R) Audio)'));
      expect(joined, contains('-loop 1'));
      expect(joined, contains('setpts=PTS-STARTPTS,fps=24'));
      expect(joined, contains('format=yuv420p[base_v]'));
      expect(joined, contains('aresample=async=1'));
      expect(joined, contains('flags=fast_bilinear'));
      expect(joined, contains('alphamerge'));
      expect(joined, contains('hflip'));
      expect(joined, contains('sidechaincompress'));
      expect(joined, contains('volume=3dB'));
      expect(joined, contains('-fps_mode cfr'));
      expect(joined, contains('-max_muxing_queue_size 1024'));
      expect(joined, contains('-c:v h264_nvenc'));
      expect(args.last, r'C:\temp\seg_000.mkv');
    });

    test('uses ddagrab GPU Desktop Duplication for primary display when useDdagrab is true', () {
      final args = builder.buildRecordingSegmentArgs(
        source: primaryDisplay,
        deviceConfig: const DeviceLayerConfig(
          resolutionPreset: CaptureResolutionPreset.hd720,
        ),
        cameraConfig: const CameraLayerConfig(
          enabled: true,
          deviceName: 'Integrated Webcam',
        ),
        soundConfig: const SoundLayerConfig(enabled: false),
        outputPath: r'C:\temp\dda_seg.mkv',
        preferredEncoder: 'libx264',
        hasWebcamInput: true,
        hasMicInput: false,
        hasSystemAudioInput: false,
        useDdagrab: true,
      );

      final joined = args.join(' ');
      expect(joined, contains('-stdin'));
      expect(joined, contains('-init_hw_device d3d11va'));
      expect(joined, contains('ddagrab=output_idx=0:framerate=24:draw_mouse=1'));
      expect(joined, contains('hwdownload,format=bgra'));
      expect(joined, isNot(contains('-f gdigrab')));
    });

    test('builds lossless MKV remux args to repair missing trailer metadata', () {
      final args = builder.buildRemuxArgs(
        inputPath: r'C:\temp\raw.mkv',
        outputPath: r'C:\temp\fixed.mkv',
      );
      expect(args.join(' '), contains('-i C:\\temp\\raw.mkv -c copy C:\\temp\\fixed.mkv'));
    });

    test('uses gdigrab title=... when capturing a specific Windows application window', () {
      final args = builder.buildRecordingSegmentArgs(
        source: browserWindow,
        deviceConfig: const DeviceLayerConfig(),
        cameraConfig: const CameraLayerConfig(enabled: false),
        soundConfig: const SoundLayerConfig(enabled: false),
        outputPath: r'C:\temp\win_seg.mkv',
        preferredEncoder: 'libx264',
        hasWebcamInput: false,
        hasMicInput: false,
        hasSystemAudioInput: false,
      );

      expect(args, contains('title=Google Chrome'));
      expect(args, contains('libx264'));
    });

    test('emits live 15fps MJPEG preview pipe when emitLiveCameraPreviewPipe is true', () {
      final args = builder.buildRecordingSegmentArgs(
        source: primaryDisplay,
        deviceConfig: const DeviceLayerConfig(),
        cameraConfig: const CameraLayerConfig(
          enabled: true,
          deviceName: 'Integrated Webcam',
          diameterPx: 180,
        ),
        soundConfig: const SoundLayerConfig(enabled: false),
        outputPath: r'C:\temp\live_seg.mkv',
        preferredEncoder: 'h264_amf',
        hasWebcamInput: true,
        hasMicInput: false,
        hasSystemAudioInput: false,
        emitLiveCameraPreviewPipe: true,
      );

      final joined = args.join(' ');
      expect(joined, contains('split=2[cam_sq][cam_prev_in]'));
      expect(joined, contains('fps=15,scale=180:180:flags=fast_bilinear,format=yuvj420p[cam_prev]'));
      expect(joined, contains('-map [cam_prev] -c:v mjpeg -q:v 7 -max_muxing_queue_size 256 -f mjpeg pipe:1'));
      expect(args.last, 'pipe:1');
    });

    test('uses libx264 ultrafast zerolatency for AMD live capture while preserving h264_amf for export', () {
      final liveArgs = builder.buildRecordingSegmentArgs(
        source: primaryDisplay,
        deviceConfig: const DeviceLayerConfig(),
        cameraConfig: const CameraLayerConfig(enabled: false),
        soundConfig: const SoundLayerConfig(enabled: false),
        outputPath: r'C:\temp\amd_live.mkv',
        preferredEncoder: 'h264_amf',
        hasWebcamInput: false,
        hasMicInput: false,
        hasSystemAudioInput: false,
      );
      expect(liveArgs.join(' '), contains('-c:v libx264 -preset ultrafast -tune zerolatency'));

      final exportArgs = builder.buildExportArgs(
        inputPath: r'C:\temp\amd_live.mkv',
        outputPath: r'C:\temp\amd_export.mp4',
        settings: const ExportSettings(
          title: 'AMD Export',
          container: ExportContainerFormat.mp4,
          fastMode: true,
          trimEndSeconds: 10,
        ),
        preferredEncoder: 'h264_amf',
      );
      expect(exportArgs.join(' '), contains('-c:v h264_amf'));
    });

    test('computes Camera Circle overlay geometry cleanly for all anchors and free drag', () {
      final tl = builder.computeCameraOverlayGeometry(
        camera: const CameraLayerConfig(anchor: CameraAnchor.tl, diameterPx: 180),
        canvasWidth: 1280,
        canvasHeight: 720,
      );
      final br = builder.computeCameraOverlayGeometry(
        camera: const CameraLayerConfig(anchor: CameraAnchor.br, diameterPx: 180),
        canvasWidth: 1280,
        canvasHeight: 720,
      );
      final free = builder.computeCameraOverlayGeometry(
        camera: const CameraLayerConfig(
          anchor: CameraAnchor.free,
          normalizedX: 0.5,
          normalizedY: 0.5,
          diameterPx: 180,
        ),
        canvasWidth: 1280,
        canvasHeight: 720,
      );

      expect(tl.diameter % 2, 0);
      expect(tl.x, lessThan(br.x));
      expect(tl.y, lessThan(br.y));
      expect(free.x, greaterThan(tl.x));
      expect(free.x, lessThan(br.x));
    });
  });

  group('FfmpegCommandBuilder - Trim & Export', () {
    test('builds MP4 fast mode export with trim, -14 LUFS, and faststart', () {
      final args = builder.buildExportArgs(
        inputPath: r'C:\ArdiStudio\raw\take01.mkv',
        outputPath: r'C:\ArdiStudio\exports\take01.mp4',
        settings: const ExportSettings(
          title: 'Demo',
          container: ExportContainerFormat.mp4,
          resolution: ExportResolutionPreset.hd720,
          normalizeLufs: true,
          fastMode: true,
          trimStartSeconds: 8,
          trimEndSeconds: 68,
        ),
        preferredEncoder: 'h264_qsv',
      );

      final joined = args.join(' ');
      expect(joined, contains('-ss 8'));
      expect(joined, contains('-t 60'));
      expect(joined, contains('loudnorm=I=-14:TP=-1.5:LRA=11'));
      expect(joined, contains('-c:v h264_qsv'));
      expect(joined, contains('-movflags +faststart'));
    });

    test('builds 9:16 Instagram Reels vertical framing and WebM VP8/Opus encoding', () {
      final args = builder.buildExportArgs(
        inputPath: 'in.mkv',
        outputPath: 'out.webm',
        settings: const ExportSettings(
          title: 'Reels Clip',
          container: ExportContainerFormat.webm,
          resolution: ExportResolutionPreset.reels,
          fastMode: true,
          trimStartSeconds: 5,
          trimEndSeconds: 35,
        ),
        preferredEncoder: 'libx264',
      );

      final joined = args.join(' ');
      expect(joined, contains('720:1280'));
      expect(joined, contains('boxblur=24:4'));
      expect(joined, contains('-c:v libvpx'));
      expect(joined, contains('-c:a libopus'));
    });

    test('parses FFmpeg -progress pipe:1 telemetry accurately', () {
      const settings = ExportSettings(
        title: 'Test',
        trimStartSeconds: 0,
        trimEndSeconds: 60,
      );
      final progress = builder.parseProgressBlock(
        kv: {
          'frame': '900',
          'out_time_us': '30000000',
          'speed': '2.0x',
          'progress': 'continue',
        },
        totalFrames: 1800,
        targetDurationSeconds: 60,
        settings: settings,
      );

      expect(progress.status, RenderStatus.rendering);
      expect(progress.percent, 50);
      expect(progress.currentFrame, 900);
      expect(progress.speedMultiplier, 2.0);
      expect(progress.etaSeconds, 15);
    });

    test('parses Windows DirectShow device list from FFmpeg output', () {
      const sample = '''
[dshow @ 000001] "Integrated Webcam" (video)
[dshow @ 000001]   Alternative name "@device_pnp_usb"
[dshow @ 000001] "Microphone (Realtek(R) Audio)" (audio)
[dshow @ 000001] "Stereo Mix (Realtek(R) Audio)" (audio)
''';
      final parsed = FfmpegBinaryLocator.parseDirectShowDeviceOutput(sample);
      expect(parsed.video, ['Integrated Webcam']);
      expect(
        parsed.audio,
        ['Microphone (Realtek(R) Audio)', 'Stereo Mix (Realtek(R) Audio)'],
      );
    });
  });
}
