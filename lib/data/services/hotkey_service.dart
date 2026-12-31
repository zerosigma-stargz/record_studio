import 'dart:async';
import 'dart:ffi';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

typedef _GetAsyncKeyStateNative = Int16 Function(Int32 vKey);
typedef _GetAsyncKeyStateDart = int Function(int vKey);

/// Crash-safe Windows global & in-app shortcut service without third-party
/// C++ hotkey plugins (`hotkey_manager_windows_plugin.dll` caused 0xc0000409).
///
/// Shortcuts:
/// - `F9`  (global via Win32 `GetAsyncKeyState`): Start / Stop Recording
/// - `F10` (global via Win32 `GetAsyncKeyState`): Pause / Resume Recording
/// - `Ctrl+M` (in-app via `HardwareKeyboard`): Add Timestamp Marker
class HotkeyService {
  HotkeyService({this.enabled = true});

  final bool enabled;

  static const int _vkF9 = 0x78;
  static const int _vkF10 = 0x79;

  bool _registered = false;
  Timer? _pollTimer;
  _GetAsyncKeyStateDart? _getAsyncKeyState;
  bool _f9WasDown = false;
  bool _f10WasDown = false;
  KeyEventCallback? _keyHandler;

  Future<void> registerStudioHotkeys({
    required VoidCallback onToggleRecord,
    required VoidCallback onTogglePause,
    required VoidCallback onAddTimestamp,
  }) async {
    if (!enabled || kIsWeb || !Platform.isWindows || _registered) return;

    // 1. In-app Ctrl+M via Flutter's HardwareKeyboard (pure Dart, crash-free)
    _keyHandler = (KeyEvent event) {
      if (event is KeyDownEvent &&
          event.logicalKey == LogicalKeyboardKey.keyM &&
          HardwareKeyboard.instance.isControlPressed) {
        onAddTimestamp();
        return true;
      }
      return false;
    };
    HardwareKeyboard.instance.addHandler(_keyHandler!);

    // 2. Global F9 / F10 via Win32 user32.dll GetAsyncKeyState polling.
    // Works even when Ardi Studio is minimized during recording, and never
    // conflicts with other apps' RegisterHotKey registrations.
    try {
      final user32 = DynamicLibrary.open('user32.dll');
      _getAsyncKeyState = user32.lookupFunction<_GetAsyncKeyStateNative,
          _GetAsyncKeyStateDart>('GetAsyncKeyState');

      // Seed initial state so held keys at launch don't trigger immediately.
      _f9WasDown = (_getAsyncKeyState!(_vkF9) & 0x8000) != 0;
      _f10WasDown = (_getAsyncKeyState!(_vkF10) & 0x8000) != 0;

      _pollTimer?.cancel();
      _pollTimer = Timer.periodic(const Duration(milliseconds: 120), (_) {
        final fn = _getAsyncKeyState;
        if (fn == null) return;
        try {
          final f9Down = (fn(_vkF9) & 0x8000) != 0;
          if (f9Down && !_f9WasDown) {
            onToggleRecord();
          }
          _f9WasDown = f9Down;

          final f10Down = (fn(_vkF10) & 0x8000) != 0;
          if (f10Down && !_f10WasDown) {
            onTogglePause();
          }
          _f10WasDown = f10Down;
        } catch (_) {
          // Ignore transient Win32 read errors safely.
        }
      });
    } catch (_) {
      // Gracefully skip global polling if user32.dll is unavailable.
    }

    _registered = true;
  }

  Future<void> dispose() async {
    _pollTimer?.cancel();
    _pollTimer = null;
    if (_keyHandler != null) {
      HardwareKeyboard.instance.removeHandler(_keyHandler!);
      _keyHandler = null;
    }
    _getAsyncKeyState = null;
    _registered = false;
  }
}
