import 'dart:io';

import 'package:ardi_studio/app.dart';
import 'package:ardi_studio/data/repositories/takes_repository.dart';
import 'package:ardi_studio/data/services/hotkey_service.dart';
import 'package:ardi_studio/data/services/webcam_preview_service.dart';
import 'package:ardi_studio/data/services/win32_audio_meter_service.dart';
import 'package:ardi_studio/data/services/win32_capture_source_service.dart';
import 'package:ardi_studio/ui/core/theme/ardi_typography.dart';
import 'package:ardi_studio/ui/features/library/view_models/takes_library_view_model.dart';
import 'package:ardi_studio/ui/features/preview_export/view_models/export_view_model.dart';
import 'package:ardi_studio/ui/features/studio/view_models/studio_view_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory tempRoot;
  late TakesRepository repo;
  late StudioViewModel studioVm;
  late ExportViewModel exportVm;
  late TakesLibraryViewModel libVm;

  setUpAll(() {
    ArdiTypography.useSystemFallbackFonts = true;
  });

  setUp(() async {
    tempRoot = Directory.systemTemp.createTempSync('ardi_smoke_test_');
    repo = TakesRepository(rootDirectoryOverride: tempRoot);
    studioVm = StudioViewModel(
      takesRepository: repo,
      captureSourceService: Win32CaptureSourceService(enableNativeCalls: false),
      webcamService: WebcamPreviewService(enableNativeCamera: false),
      hotkeyService: HotkeyService(enabled: false),
      audioMeterService: Win32AudioMeterService(enableNativeMeter: false),
      enableWindowMinimize: false,
      enableLivePreviewPolling: false,
    );
    exportVm = ExportViewModel(takesRepository: repo, enableMediaKit: false);
    libVm = TakesLibraryViewModel(repository: repo);
  });

  tearDown(() {
    studioVm.dispose();
    exportVm.dispose();
    libVm.dispose();
    if (tempRoot.existsSync()) {
      tempRoot.deleteSync(recursive: true);
    }
  });

  testWidgets('ArdiStudioApp boots cleanly to Recording Studio', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ArdiStudioApp(
        takesRepository: repo,
        studioViewModel: studioVm,
        exportViewModel: exportVm,
        takesLibraryViewModel: libVm,
        autoInitialize: false,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.text('Ardi Studio'), findsOneWidget);
    expect(find.text('Start Recording'), findsOneWidget);
  });
}
