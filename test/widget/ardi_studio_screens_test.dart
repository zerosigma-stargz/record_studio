import 'dart:io';

import 'package:ardi_studio/app.dart';
import 'package:ardi_studio/data/repositories/takes_repository.dart';
import 'package:ardi_studio/data/services/hotkey_service.dart';
import 'package:ardi_studio/data/services/webcam_preview_service.dart';
import 'package:ardi_studio/data/services/win32_audio_meter_service.dart';
import 'package:ardi_studio/data/services/win32_capture_source_service.dart';
import 'package:ardi_studio/domain/models/take_record.dart';
import 'package:ardi_studio/ui/core/theme/ardi_colors.dart';
import 'package:ardi_studio/ui/core/theme/ardi_typography.dart';
import 'package:ardi_studio/ui/features/library/view_models/takes_library_view_model.dart';
import 'package:ardi_studio/ui/features/preview_export/view_models/export_view_model.dart';
import 'package:ardi_studio/ui/features/studio/view_models/studio_view_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempRoot;
  late TakesRepository repo;
  late StudioViewModel studioVm;
  late ExportViewModel exportVm;
  late TakesLibraryViewModel libraryVm;

  setUpAll(() {
    ArdiTypography.useSystemFallbackFonts = true;
  });

  setUp(() async {
    tempRoot = Directory.systemTemp.createTempSync('ardi_widget_test_');
    repo = TakesRepository(rootDirectoryOverride: tempRoot);
    await repo.addTake(
      TakeRecord(
        id: 'take-demo-1',
        takeCode: 'TAKE 04',
        title: 'Product Walkthrough',
        createdAt: DateTime(2026, 12, 31, 9, 42),
        rawVideoPath: '',
        durationSeconds: 258,
        trimStartSeconds: 8,
        trimEndSeconds: 242,
        fileSizeBytes: 68 * 1024 * 1024,
        status: TakeStatus.exported,
        starred: true,
      ),
    );

    studioVm = StudioViewModel(
      takesRepository: repo,
      captureSourceService: Win32CaptureSourceService(enableNativeCalls: false),
      webcamService: WebcamPreviewService(enableNativeCamera: false),
      hotkeyService: HotkeyService(enabled: false),
      audioMeterService: Win32AudioMeterService(enableNativeMeter: false),
      enableWindowMinimize: false,
      enableLivePreviewPolling: false,
    );
    exportVm = ExportViewModel(
      takesRepository: repo,
      enableMediaKit: false,
    );
    libraryVm = TakesLibraryViewModel(repository: repo);
    await libraryVm.load();
    await exportVm.loadTake(libraryVm.allTakes.first);
  });

  tearDown(() {
    studioVm.dispose();
    exportVm.dispose();
    libraryVm.dispose();
    if (tempRoot.existsSync()) {
      tempRoot.deleteSync(recursive: true);
    }
  });

  testWidgets('navigates all 4 Ardi Studio screens with DESIGN.md fidelity and zero overflows',
      (tester) async {
    tester.view.physicalSize = const Size(1440, 960);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    Future<void> pumpFrame() async {
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
    }

    await tester.pumpWidget(
      ArdiStudioApp(
        takesRepository: repo,
        studioViewModel: studioVm,
        exportViewModel: exportVm,
        takesLibraryViewModel: libraryVm,
        autoInitialize: false,
      ),
    );
    await pumpFrame();

    // Verify Screen 1: Recording Studio + DESIGN.md background color
    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
    expect(scaffold.backgroundColor, ArdiColors.background);
    expect(find.text('Ardi Studio'), findsOneWidget);
    expect(find.text('Capture Layers'), findsOneWidget);
    expect(find.text('Camera Circle Settings'), findsOneWidget);
    expect(find.text('Recording Timestamps'), findsOneWidget);

    // Switch layer to Sound Integration
    await tester.tap(find.text('Sound Integration').first);
    await pumpFrame();
    expect(find.text('Primary Microphone'), findsOneWidget);

    // Open Quick Sources Modal -> Open Full Device Display Selection Screen
    await tester.tap(find.text('Sources'));
    await pumpFrame();
    expect(find.text('Input & Capture Sources'), findsOneWidget);

    await tester.tap(find.text('Buka Pengaturan Lengkap'));
    await pumpFrame();
    expect(find.text('Device Display Selection'), findsOneWidget);
    expect(find.text('Device Layer Settings'), findsOneWidget);

    // Return to Studio
    await tester.tap(find.text('Back to Studio'));
    await pumpFrame();
    expect(find.text('Capture Layers'), findsOneWidget);

    // Navigate to Screen 3: Post-Recording Preview & Export
    await tester.tap(find.text('Preview & Export'));
    await pumpFrame();
    expect(find.text('Post-Recording Preview & Export'), findsOneWidget);
    expect(find.text('Quick Trim Range'), findsOneWidget);
    expect(find.text('Mode Cepat (Hardware / Hemat CPU)'), findsOneWidget);

    // Navigate to Screen 4: Takes & Recordings Library
    await tester.tap(find.text('Takes Library'));
    await pumpFrame();
    expect(find.text('Takes & Recordings Library'), findsOneWidget);
    expect(find.text('Take Inspector'), findsOneWidget);
    expect(find.text('TAKE 04 · Product Walkthrough'), findsOneWidget);
  });
}
