import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart';
import 'package:window_manager/window_manager.dart';

import 'app.dart';
import 'ui/core/theme/ardi_colors.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Defensive Dart error boundaries so transient driver/UI exceptions never
  // force-close the desktop studio unexpectedly.
  FlutterError.onError = (FlutterErrorDetails details) {
    FlutterError.presentError(details);
    debugPrint('ArdiStudio FlutterError: ${details.exceptionAsString()}');
  };
  PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
    debugPrint('ArdiStudio PlatformError: $error\n$stack');
    return true;
  };

  if (!kIsWeb && Platform.isWindows) {
    MediaKit.ensureInitialized();
    await windowManager.ensureInitialized();

    const windowOptions = WindowOptions(
      size: Size(1360, 860),
      minimumSize: Size(1100, 720),
      center: true,
      backgroundColor: ArdiColors.background,
      skipTaskbar: false,
      titleBarStyle: TitleBarStyle.hidden,
      title: 'Ardi Studio',
    );

    await windowManager.waitUntilReadyToShow(windowOptions, () async {
      await windowManager.show();
      await windowManager.focus();
    });
  }

  runApp(const ArdiStudioApp());
}
