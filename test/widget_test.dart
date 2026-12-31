import 'dart:io';

import 'package:ardi_studio/app.dart';
import 'package:ardi_studio/data/repositories/takes_repository.dart';
import 'package:ardi_studio/data/services/hotkey_service.dart';
import 'package:ardi_studio/data/services/webcam_preview_service.dart';
import 'package:ardi_studio/data/services/win32_capture_source_service.dart';
import 'package:ardi_studio/ui/core/theme/ardi_typography.dart';
import 'package:ardi_studio/ui/features/library/view_models/takes_library_view_model.dart';
import 'package:ardi_studio/ui/features/preview_export/view_models/export_view_model.dart';
import 'package:ardi_studio/ui/features/studio/view_models/studio_view_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(() {
    ArdiTypography.useSystemFallbackFonts = true;
  });

  testWidgets('ArdiStudioApp boots cleanly to Recording Studio', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final tmp = await Directory.systemTemp.createTemp('ardi_smoke_test_');
    addTearDown(() async {
      if (await tmp.exists()) await tmp.delete(recursive: true);
    });

    final repo = TakesRepository(rootDirectoryOverride: tmp);
    final studioVm = StudioViewModel(
      takesRepository: repo,
      captureSourceService: Win32CaptureSourceService(enableNativeCalls: false),
      webcamService: WebcamPreviewService(enableNativeCamera: false),
      hotkeyService: HotkeyService(enabled: false),
      enableWindowMinimize: false,
      enableLivePreviewPolling: false,
    );
    final exportVm = ExportViewModel(takesRepository: repo, enableMediaKit: false);
    final libVm = TakesLibraryViewModel(repository: repo);
    addTearDown(() {
      studioVm.dispose();
      exportVm.dispose();
      libVm.dispose();
    });

    await tester.pumpWidget(
      ArdiStudioApp(
        takesRepository: repo,
        studioViewModel: studioVm,
        exportViewModel: exportVm,
        takesLibraryViewModel: libVm,
        autoInitialize: false,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Ardi Studio'), findsOneWidget);
    expect(find.text('Start Recording'), findsOneWidget);
  });
}
