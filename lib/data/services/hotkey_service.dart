import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:hotkey_manager/hotkey_manager.dart';

/// Registers Windows global shortcuts for hands-free studio recording:
/// - `F9` : Start / Stop Recording
/// - `F10`: Pause / Resume Recording
/// - `Ctrl+M`: Add Timestamp Marker
class HotkeyService {
  HotkeyService({this.enabled = true});

  final bool enabled;
  bool _registered = false;

  Future<void> registerStudioHotkeys({
    required VoidCallback onToggleRecord,
    required VoidCallback onTogglePause,
    required VoidCallback onAddTimestamp,
  }) async {
    if (!enabled || kIsWeb || !Platform.isWindows || _registered) return;
    try {
      await hotKeyManager.unregisterAll();

      await hotKeyManager.register(
        HotKey(
          key: PhysicalKeyboardKey.f9,
          scope: HotKeyScope.system,
        ),
        keyDownHandler: (_) => onToggleRecord(),
      );

      await hotKeyManager.register(
        HotKey(
          key: PhysicalKeyboardKey.f10,
          scope: HotKeyScope.system,
        ),
        keyDownHandler: (_) => onTogglePause(),
      );

      await hotKeyManager.register(
        HotKey(
          key: PhysicalKeyboardKey.keyM,
          modifiers: [HotKeyModifier.control],
          scope: HotKeyScope.inapp,
        ),
        keyDownHandler: (_) => onAddTimestamp(),
      );

      _registered = true;
    } catch (_) {
      // Gracefully ignore if hotkey is already claimed by another Windows app.
    }
  }

  Future<void> dispose() async {
    if (!enabled || kIsWeb || !Platform.isWindows || !_registered) return;
    try {
      await hotKeyManager.unregisterAll();
    } catch (_) {}
    _registered = false;
  }
}
