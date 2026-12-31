import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';

import '../theme/ardi_colors.dart';
import '../theme/ardi_tokens.dart';
import '../theme/ardi_typography.dart';

/// Custom 32px frameless Windows title bar matching the Stitch studio chrome.
class ArdiWindowTitleBar extends StatefulWidget {
  const ArdiWindowTitleBar({
    super.key,
    required this.screenTitle,
  });

  final String screenTitle;

  @override
  State<ArdiWindowTitleBar> createState() => _ArdiWindowTitleBarState();
}

class _ArdiWindowTitleBarState extends State<ArdiWindowTitleBar> {
  bool _isMaximized = false;

  bool get _isDesktopWindows => !kIsWeb && Platform.isWindows;

  @override
  void initState() {
    super.initState();
    _syncMaximized();
  }

  Future<void> _syncMaximized() async {
    if (!_isDesktopWindows) return;
    try {
      final max = await windowManager.isMaximized();
      if (mounted) {
        setState(() => _isMaximized = max);
      }
    } catch (_) {
      // Safe no-op in headless widget tests.
    }
  }

  Future<void> _minimize() async {
    if (!_isDesktopWindows) return;
    try {
      await windowManager.minimize();
    } catch (_) {}
  }

  Future<void> _toggleMaximize() async {
    if (!_isDesktopWindows) return;
    try {
      if (_isMaximized) {
        await windowManager.unmaximize();
      } else {
        await windowManager.maximize();
      }
      await _syncMaximized();
    } catch (_) {}
  }

  Future<void> _close() async {
    if (!_isDesktopWindows) return;
    try {
      await windowManager.close();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final bar = Container(
      height: 32,
      padding: const EdgeInsets.symmetric(horizontal: ArdiSpacing.gutterMd),
      decoration: const BoxDecoration(
        color: ArdiColors.surfaceContainerLowest,
        border: Border(
          bottom: BorderSide(color: ArdiColors.outlineVariant, width: 1),
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.radio_button_checked,
            size: 15,
            color: ArdiColors.primary,
          ),
          const SizedBox(width: ArdiSpacing.gutterXs),
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onPanStart: (_) {
                if (_isDesktopWindows) {
                  try {
                    windowManager.startDragging();
                  } catch (_) {}
                }
              },
              onDoubleTap: _toggleMaximize,
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Ardi Studio — ${widget.screenTitle}',
                  style: ArdiTypography.monoSm(
                    color: ArdiColors.onSurfaceVariant,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _WindowControlButton(
                tooltip: 'Sembunyikan / Minimize',
                icon: Icons.remove,
                iconSize: 16,
                onPressed: _minimize,
              ),
              const SizedBox(width: 4),
              _WindowControlButton(
                tooltip: _isMaximized ? 'Restore' : 'Maximize',
                icon: _isMaximized ? Icons.filter_none : Icons.crop_square,
                iconSize: 14,
                onPressed: _toggleMaximize,
              ),
              const SizedBox(width: 4),
              _WindowControlButton(
                tooltip: 'Tutup Aplikasi',
                icon: Icons.close,
                iconSize: 16,
                hoverColor: ArdiColors.error,
                hoverForeground: ArdiColors.onRecording,
                onPressed: _close,
              ),
            ],
          ),
        ],
      ),
    );

    return bar;
  }
}

class _WindowControlButton extends StatefulWidget {
  const _WindowControlButton({
    required this.tooltip,
    required this.icon,
    required this.iconSize,
    required this.onPressed,
    this.hoverColor = ArdiColors.surfaceContainerHigh,
    this.hoverForeground = ArdiColors.onSurface,
  });

  final String tooltip;
  final IconData icon;
  final double iconSize;
  final VoidCallback onPressed;
  final Color hoverColor;
  final Color hoverForeground;

  @override
  State<_WindowControlButton> createState() => _WindowControlButtonState();
}

class _WindowControlButtonState extends State<_WindowControlButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: widget.tooltip,
      child: MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: widget.onPressed,
          child: AnimatedContainer(
            duration: ArdiMotion.stateChange,
            curve: ArdiMotion.stateChangeCurve,
            width: 32,
            height: 24,
            decoration: BoxDecoration(
              color: _hovered ? widget.hoverColor : Colors.transparent,
              borderRadius: ArdiRadius.smBorder,
            ),
            alignment: Alignment.center,
            child: Icon(
              widget.icon,
              size: widget.iconSize,
              color: _hovered
                  ? widget.hoverForeground
                  : ArdiColors.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}
