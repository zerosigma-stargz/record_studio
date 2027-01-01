import 'dart:io';

import 'package:ardi_studio/data/repositories/takes_repository.dart';
import 'package:ardi_studio/data/services/hotkey_service.dart';
import 'package:ardi_studio/data/services/webcam_preview_service.dart';
import 'package:ardi_studio/data/services/win32_audio_meter_service.dart';
import 'package:ardi_studio/data/services/win32_capture_source_service.dart';
import 'package:ardi_studio/domain/models/export_settings.dart';
import 'package:ardi_studio/domain/models/studio_config.dart';
import 'package:ardi_studio/domain/models/take_record.dart';
import 'package:ardi_studio/ui/features/library/view_models/takes_library_view_model.dart';
import 'package:ardi_studio/ui/features/preview_export/view_models/export_view_model.dart';
import 'package:ardi_studio/ui/features/studio/view_models/studio_view_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory tempRoot;
  late TakesRepository repo;

  setUp(() async {
    tempRoot = await Directory.systemTemp.createTemp('ardi_vm_test_');
    repo = TakesRepository(rootDirectoryOverride: tempRoot);
  });

  tearDown(() async {
    if (await tempRoot.exists()) {
      await tempRoot.delete(recursive: true);
    }
  });

  test('WebcamPreviewService.normalizeFriendlyName strips Media Foundation USB path', () {
    expect(
      WebcamPreviewService.normalizeFriendlyName(
        r'Integrated Webcam <\\?\usb#vid_0c45&pid_671e&mi_00#6&1234&0&0000>',
      ),
      'Integrated Webcam',
    );
    expect(
      WebcamPreviewService.normalizeFriendlyName('  Integrated Webcam  '),
      'Integrated Webcam',
    );
    expect(WebcamPreviewService.normalizeFriendlyName(''), '');
  });

  test('StudioViewModel handles layers, camera framing, timestamps, and recording states', () async {
    final vm = StudioViewModel(
      takesRepository: repo,
      captureSourceService: Win32CaptureSourceService(enableNativeCalls: false),
      webcamService: WebcamPreviewService(enableNativeCamera: false),
      hotkeyService: HotkeyService(enabled: false),
      audioMeterService: Win32AudioMeterService(enableNativeMeter: false),
      enableWindowMinimize: false,
      enableLivePreviewPolling: false,
    );
    addTearDown(vm.dispose);

    expect(vm.selectedLayer, StudioLayerType.camera);
    vm.selectLayer(StudioLayerType.sound);
    expect(vm.selectedLayer, StudioLayerType.sound);

    vm.updateCameraDiameter(220);
    vm.updateRingWeight(5);
    vm.updateRingSwatch(RingSwatch.cyan);
    vm.dragCameraToNormalized(0.35, 0.45);
    expect(vm.cameraConfig.anchor, CameraAnchor.free);
    expect(vm.cameraConfig.diameterPx, 220);

    vm.resetFraming();
    expect(vm.cameraConfig.diameterPx, 180);
    expect(vm.cameraConfig.ringSwatch, RingSwatch.amber);
    expect(vm.cameraConfig.anchor, CameraAnchor.br);

    final initialMarkers = vm.timestamps.length;
    vm.addTimestampMarker();
    expect(vm.timestamps.length, initialMarkers + 1);
    vm.removeTimestampMarker(vm.timestamps.last.id);
    expect(vm.timestamps.length, initialMarkers);

    // Disable countdown and test immediate recording -> pause -> resume -> stop
    vm.toggleCountdownEnabled();
    expect(vm.countdownEnabled, isFalse);

    await vm.toggleRecording();
    expect(vm.recordingState, StudioRecordingState.recording);

    await vm.togglePauseResume();
    expect(vm.recordingState, StudioRecordingState.paused);

    await vm.togglePauseResume();
    expect(vm.recordingState, StudioRecordingState.recording);

    await vm.stopRecording();
    expect(vm.recordingState, StudioRecordingState.idle);
  });

  test('ExportViewModel clamps trim bounds, updates estimates, and cycles playback speed', () async {
    final vm = ExportViewModel(takesRepository: repo, enableMediaKit: false);
    addTearDown(vm.dispose);

    final take = TakeRecord(
      id: 't1',
      takeCode: 'TAKE 01',
      title: 'Walkthrough',
      createdAt: DateTime.now(),
      rawVideoPath: '',
      durationSeconds: 180,
      trimStartSeconds: 10,
      trimEndSeconds: 160,
    );

    await vm.loadTake(take);
    expect(vm.settings.trimmedDurationSeconds, 150);

    vm.setTrimIn(200); // clamped below trimEnd (160)
    expect(vm.settings.trimStartSeconds, 159);

    vm.resetTrim();
    expect(vm.settings.trimStartSeconds, 0);
    expect(vm.settings.trimEndSeconds, 180);

    vm.updateResolution(ExportResolutionPreset.reels);
    expect(vm.settings.resolution.isVertical, isTrue);

    await vm.cyclePlaybackSpeed();
    expect(vm.playbackSpeed, 1.5);
    await vm.cyclePlaybackSpeed();
    expect(vm.playbackSpeed, 2.0);
    await vm.cyclePlaybackSpeed();
    expect(vm.playbackSpeed, 1.0);

    // Flexible timeline scrubbing & Set In / Set Out at playhead
    expect(vm.loopTrimOnly, isFalse);
    await vm.seekToMs(25000);
    expect(vm.playbackSeconds, 25);
    vm.setTrimInAtPlayhead();
    expect(vm.settings.trimStartSeconds, 25);

    await vm.stepBySeconds(15);
    expect(vm.playbackSeconds, 40);
    vm.setTrimOutAtPlayhead();
    expect(vm.settings.trimEndSeconds, 40);

    vm.toggleLoopTrimOnly();
    expect(vm.loopTrimOnly, isTrue);
  });

  test('TakesLibraryViewModel filters, searches, stars, renames, and confirms delete', () async {
    await repo.addTake(
      TakeRecord(
        id: 't1',
        takeCode: 'TAKE 01',
        title: 'Onboarding Intro',
        createdAt: DateTime.now(),
        rawVideoPath: '',
        durationSeconds: 90,
        status: TakeStatus.draft,
        starred: false,
      ),
    );
    await repo.addTake(
      TakeRecord(
        id: 't2',
        takeCode: 'TAKE 02',
        title: 'Product Walkthrough',
        createdAt: DateTime.now(),
        rawVideoPath: '',
        durationSeconds: 210,
        status: TakeStatus.exported,
        starred: true,
      ),
    );

    final vm = TakesLibraryViewModel(repository: repo);
    addTearDown(vm.dispose);

    await vm.load();
    expect(vm.filteredTakes, hasLength(2));
    expect(vm.starredCount, 1);

    vm.setFilter(TakesFilter.exported);
    expect(vm.filteredTakes.map((t) => t.id), ['t2']);

    vm.setFilter(TakesFilter.all);
    vm.setSearchQuery('onboarding');
    expect(vm.filteredTakes.map((t) => t.id), ['t1']);

    vm.setSearchQuery('');
    vm.selectTake('t1');
    await vm.renameSelectedTake('Onboarding Final');
    expect(vm.selectedTake?.title, 'Onboarding Final');

    // Two-step delete protection
    final firstTapDeleted = await vm.requestOrConfirmDeleteSelectedTake();
    expect(firstTapDeleted, isFalse);
    expect(vm.pendingDeleteConfirm, isTrue);

    final secondTapDeleted = await vm.requestOrConfirmDeleteSelectedTake();
    expect(secondTapDeleted, isTrue);
    expect(vm.allTakes, hasLength(1));
  });
}
