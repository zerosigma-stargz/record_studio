import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../../domain/models/studio_config.dart';
import '../../../core/theme/ardi_colors.dart';
import '../../../core/theme/ardi_tokens.dart';
import '../../../core/theme/ardi_typography.dart';
import '../view_models/studio_view_model.dart';

/// 16:9 Live Composition Stage matching `RecordingStudio.html`:
/// - Atmospheric radial bloom (`#8C2400`) behind the laptop frame
/// - Hardware laptop bezel + webcam lens dot + hinge lip
/// - Live Win32 screen/window preview (with fallback studio asset)
/// - Draggable & 4-corner-snappable Camera Circle (`camera_windows` live preview)
/// - On-screen timestamp burn-in HUD
/// - 3-2-1 pre-recording countdown overlay
/// - In-laptop Shoot / Pause / Record dock
class LiveStageCanvas extends StatelessWidget {
  const LiveStageCanvas({
    super.key,
    required this.viewModel,
  });

  final StudioViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final device = viewModel.deviceConfig;
    final camera = viewModel.cameraConfig;
    final sound = viewModel.soundConfig;
    final isRecording = viewModel.recordingState == StudioRecordingState.recording;
    final isPaused = viewModel.recordingState == StudioRecordingState.paused;
    final isCountdown = viewModel.recordingState == StudioRecordingState.countdown;

    return Container(
      decoration: BoxDecoration(
        color: ArdiColors.surfaceContainerLowest,
        borderRadius: ArdiRadius.xlBorder,
        border: Border.all(color: ArdiColors.outlineVariant, width: 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          // Atmospheric Nocturnal Radial Bloom (#8C2400)
          Positioned(
            top: -80,
            left: 0,
            right: 0,
            child: IgnorePointer(
              child: Center(
                child: Container(
                  width: 520,
                  height: 220,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        ArdiColors.bloom.withValues(alpha: 0.36),
                        ArdiColors.bloom.withValues(alpha: 0.0),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),

          Padding(
            padding: const EdgeInsets.all(ArdiSpacing.gutterLg),
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: AnimatedContainer(
                duration: ArdiMotion.stateChange,
                padding: EdgeInsets.all(
                  ArdiSpacing.gutterMd + (device.stagePaddingPx * 0.4),
                ),
                decoration: BoxDecoration(
                  color: ArdiColors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(
                    device.cornerRadiusPx.toDouble(),
                  ),
                  border: Border.all(color: ArdiColors.outlineVariant, width: 1),
                ),
                child: Column(
                  children: [
                    // Laptop Lid / Bezel
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.all(ArdiSpacing.gutterSm),
                        decoration: const BoxDecoration(
                          color: ArdiColors.surfaceContainerHighest,
                          borderRadius: BorderRadius.vertical(
                            top: Radius.circular(ArdiRadius.lg),
                          ),
                          border: Border.fromBorderSide(
                            BorderSide(color: ArdiColors.outlineVariant, width: 1),
                          ),
                        ),
                        child: Column(
                          children: [
                            // Webcam notch dot
                            Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: ArdiColors.surfaceContainerLowest,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: ArdiColors.outlineVariant,
                                    width: 1,
                                  ),
                                ),
                              ),
                            ),

                            // Laptop Screen Viewport
                            Expanded(
                              child: ClipRRect(
                                borderRadius: ArdiRadius.smBorder,
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: ArdiColors.surfaceContainer,
                                    borderRadius: ArdiRadius.smBorder,
                                    border: Border.all(
                                      color: ArdiColors.outlineVariant,
                                      width: 1,
                                    ),
                                  ),
                                  child: LayoutBuilder(
                                    builder: (context, constraints) {
                                      return Stack(
                                        fit: StackFit.expand,
                                        children: [
                                          // Device Capture Layer
                                          if (device.enabled)
                                            _buildDevicePreview()
                                          else
                                            _buildHiddenDeviceState(),

                                          // Top-left active display/window HUD tag
                                          if (device.enabled &&
                                              viewModel.activeSource != null)
                                            Positioned(
                                              top: ArdiSpacing.gutterSm,
                                              left: ArdiSpacing.gutterSm,
                                              child: _HudPillButton(
                                                icon: Icons.laptop_mac,
                                                iconColor: ArdiColors.primary,
                                                label: viewModel.activeSource!.tag,
                                                onTap: () => viewModel.selectLayer(
                                                  StudioLayerType.device,
                                                ),
                                              ),
                                            ),

                                          // Top-right Timestamp Burn-in HUD
                                          if (device.enabled &&
                                              viewModel.showTimestampHud)
                                            Positioned(
                                              top: ArdiSpacing.gutterSm,
                                              right: ArdiSpacing.gutterSm,
                                              child: _HudPillButton(
                                                icon: Icons.schedule,
                                                iconColor: ArdiColors.primary,
                                                label: viewModel.formattedTimecode,
                                              ),
                                            ),

                                          // Camera Circle Overlay (Draggable + Snappable)
                                          if (camera.enabled)
                                            _DraggableCameraCircle(
                                              viewModel: viewModel,
                                              viewportSize: constraints.biggest,
                                            ),

                                          // 3-2-1 Countdown Overlay
                                          if (isCountdown)
                                            _buildCountdownOverlay(),

                                          // In-Laptop Shoot & Record Dock
                                          Positioned(
                                            left: ArdiSpacing.gutterSm,
                                            right: ArdiSpacing.gutterSm,
                                            bottom: ArdiSpacing.gutterSm,
                                            child: _InLaptopControlDock(
                                              viewModel: viewModel,
                                              soundEnabled: sound.enabled,
                                              isRecording: isRecording,
                                              isPaused: isPaused,
                                              isCountdown: isCountdown,
                                            ),
                                          ),
                                        ],
                                      );
                                    },
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    // Laptop Hinge Base Lip
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: ArdiSpacing.gutterLg,
                      ),
                      child: Container(
                        height: 10,
                        decoration: const BoxDecoration(
                          color: ArdiColors.surfaceContainerHigh,
                          borderRadius: BorderRadius.vertical(
                            bottom: Radius.circular(ArdiRadius.lg),
                          ),
                          border: Border(
                            left: BorderSide(color: ArdiColors.outlineVariant),
                            right: BorderSide(color: ArdiColors.outlineVariant),
                            bottom: BorderSide(color: ArdiColors.outlineVariant),
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Container(
                          width: 64,
                          height: 4,
                          decoration: BoxDecoration(
                            color: ArdiColors.outlineVariant,
                            borderRadius: ArdiRadius.fullBorder,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDevicePreview() {
    final liveBytes = viewModel.liveScreenPreviewPng;
    if (liveBytes != null && liveBytes.isNotEmpty) {
      return Image.memory(
        liveBytes,
        fit: BoxFit.cover,
        gaplessPlayback: true,
      );
    }

    final src = viewModel.activeSource;
    return Container(
      color: ArdiColors.surfaceContainerLowest,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(ArdiSpacing.gutterXl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            src == null ? Icons.sensors : Icons.desktop_windows,
            size: 40,
            color: ArdiColors.tertiary,
          ),
          const SizedBox(height: ArdiSpacing.gutterSm),
          Text(
            src?.name ?? 'Memindai layar & jendela laptop...',
            style: ArdiTypography.titleSm(),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            src != null
                ? '${src.detailedMeta} · LIVE GDI CAPTURE'
                : 'Buka Sources → Scan Perangkat Asli untuk memilih layar Windows',
            style: ArdiTypography.monoSm(),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildHiddenDeviceState() {
    return Container(
      color: ArdiColors.surfaceContainerLow,
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.desktop_access_disabled,
            size: 32,
            color: ArdiColors.onSurfaceVariant,
          ),
          const SizedBox(height: ArdiSpacing.gutterSm),
          Text(
            'Laptop layer hidden from composite',
            style: ArdiTypography.bodyMd(color: ArdiColors.onSurfaceVariant),
          ),
        ],
      ),
    );
  }

  Widget _buildCountdownOverlay() {
    return Container(
      color: ArdiColors.background.withValues(alpha: 0.78),
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 96,
            height: 96,
            decoration: BoxDecoration(
              color: ArdiColors.surfaceContainerHighest,
              shape: BoxShape.circle,
              border: Border.all(color: ArdiColors.primary, width: 2),
            ),
            alignment: Alignment.center,
            child: Text(
              '${viewModel.countdownLeft}',
              style: ArdiTypography.displayMd(color: ArdiColors.primary),
            ),
          ),
          const SizedBox(height: ArdiSpacing.gutterSm),
          Text(
            'GET READY · RECORDING IN',
            style: ArdiTypography.monoSm(color: ArdiColors.onSurface),
          ),
        ],
      ),
    );
  }
}

class _DraggableCameraCircle extends StatelessWidget {
  const _DraggableCameraCircle({
    required this.viewModel,
    required this.viewportSize,
  });

  final StudioViewModel viewModel;
  final Size viewportSize;

  @override
  Widget build(BuildContext context) {
    final camera = viewModel.cameraConfig;
    final diameter = (camera.diameterPx * 0.68)
        .clamp(68.0, (viewportSize.height * 0.55).clamp(72.0, 200.0));

    final maxLeft = (viewportSize.width - diameter - 10).clamp(8.0, double.infinity);
    final maxTop = (viewportSize.height - diameter - 54).clamp(8.0, double.infinity);

    double left;
    double top;
    switch (camera.anchor) {
      case CameraAnchor.tl:
        left = 14;
        top = 42;
      case CameraAnchor.tr:
        left = maxLeft - 4;
        top = 42;
      case CameraAnchor.bl:
        left = 14;
        top = maxTop;
      case CameraAnchor.br:
        left = maxLeft - 4;
        top = maxTop;
      case CameraAnchor.free:
        left = (camera.normalizedX * maxLeft).clamp(8.0, maxLeft);
        top = (camera.normalizedY * maxTop).clamp(8.0, maxTop);
    }

    return Positioned(
      left: left,
      top: top,
      child: GestureDetector(
        onTap: () => viewModel.selectLayer(StudioLayerType.camera),
        onPanUpdate: (details) {
          final nextLeft = (left + details.delta.dx).clamp(8.0, maxLeft);
          final nextTop = (top + details.delta.dy).clamp(8.0, maxTop);
          viewModel.dragCameraToNormalized(
            maxLeft > 0 ? nextLeft / maxLeft : 0.0,
            maxTop > 0 ? nextTop / maxTop : 0.0,
          );
        },
        child: MouseRegion(
          cursor: SystemMouseCursors.grab,
          child: AnimatedContainer(
            duration: ArdiMotion.stateChange,
            curve: ArdiMotion.stateChangeCurve,
            width: diameter,
            height: diameter,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: ArdiColors.surfaceContainerHighest,
              border: camera.ringWeightPx > 0
                  ? Border.all(
                      color: Color(camera.ringSwatch.argb),
                      width: camera.ringWeightPx.toDouble(),
                    )
                  : null,
              boxShadow: [
                BoxShadow(
                  color: ArdiColors.background.withValues(alpha: 0.7),
                  blurRadius: 12,
                  spreadRadius: 2,
                ),
              ],
            ),
            child: ClipOval(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ValueListenableBuilder<Uint8List?>(
                    valueListenable: viewModel.liveRecordingCameraFrameNotifier,
                    builder: (context, liveRecFrame, _) {
                      Widget feed;
                      var alreadyMirroredByFfmpeg = false;
                      final ctrl = viewModel.cameraController;
                      if (ctrl != null && ctrl.value.isInitialized) {
                        final previewSize = ctrl.value.previewSize;
                        final rawW = previewSize?.width ?? 640.0;
                        final rawH = previewSize?.height ?? 480.0;
                        final naturalW =
                            rawW > 0 && rawH > 0 ? math.max(rawW, rawH) : 640.0;
                        final naturalH =
                            rawW > 0 && rawH > 0 ? math.min(rawW, rawH) : 480.0;
                        feed = FittedBox(
                          fit: BoxFit.cover,
                          clipBehavior: Clip.hardEdge,
                          child: SizedBox(
                            width: naturalW,
                            height: naturalH,
                            child: ctrl.buildPreview(),
                          ),
                        );
                      } else if (liveRecFrame != null &&
                          liveRecFrame.isNotEmpty) {
                        alreadyMirroredByFfmpeg = true;
                        feed = Image.memory(
                          liveRecFrame,
                          fit: BoxFit.cover,
                          gaplessPlayback: true,
                        );
                      } else if (viewModel.isRecordingOrPaused) {
                        feed = Container(
                          color: ArdiColors.surfaceContainerHighest,
                          alignment: Alignment.center,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.videocam,
                                size: 24,
                                color: ArdiColors.primary,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'STARTING CAM...',
                                style: ArdiTypography.monoSm(
                                  color: ArdiColors.onSurface,
                                ),
                              ),
                            ],
                          ),
                        );
                      } else {
                        final hasDevice = camera.deviceName.isNotEmpty;
                        feed = Container(
                          color: ArdiColors.surfaceContainerHighest,
                          alignment: Alignment.center,
                          padding: const EdgeInsets.all(8),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                hasDevice ? Icons.videocam : Icons.videocam_off,
                                size: 28,
                                color: hasDevice
                                    ? ArdiColors.primary
                                    : ArdiColors.onSurfaceVariant,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                hasDevice ? 'WEBCAM LIVE' : 'NO CAMERA',
                                style: ArdiTypography.monoSm(
                                  color: hasDevice
                                      ? ArdiColors.onSurface
                                      : ArdiColors.onSurfaceVariant,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        );
                      }

                      if (camera.mirror && !alreadyMirroredByFfmpeg) {
                        feed = Transform.flip(flipX: true, child: feed);
                      }
                      return feed;
                    },
                  ),
                  if (camera.softBlur)
                    IgnorePointer(
                      child: Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(
                            colors: [
                              Colors.transparent,
                              ArdiColors.background.withValues(alpha: 0.36),
                            ],
                            stops: const [0.62, 1.0],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _InLaptopControlDock extends StatelessWidget {
  const _InLaptopControlDock({
    required this.viewModel,
    required this.soundEnabled,
    required this.isRecording,
    required this.isPaused,
    required this.isCountdown,
  });

  final StudioViewModel viewModel;
  final bool soundEnabled;
  final bool isRecording;
  final bool isPaused;
  final bool isCountdown;

  @override
  Widget build(BuildContext context) {
    final timeColor = isRecording
        ? ArdiColors.recording
        : (isPaused ? ArdiColors.warning : ArdiColors.onSurfaceVariant);

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: ArdiSpacing.gutterMd,
        vertical: 5,
      ),
      decoration: BoxDecoration(
        color: ArdiColors.surfaceContainerLowest.withValues(alpha: 0.94),
        borderRadius: ArdiRadius.fullBorder,
        border: Border.all(color: ArdiColors.outlineVariant, width: 1),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: InkWell(
              borderRadius: ArdiRadius.fullBorder,
              onTap: () => viewModel.selectLayer(StudioLayerType.sound),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: soundEnabled
                            ? ArdiColors.success
                            : ArdiColors.outline,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        'INTERNAL MIC + SYS',
                        style: ArdiTypography.monoSm(color: ArdiColors.onSurface),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: ArdiSpacing.gutterSm),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                viewModel.formattedTimecode,
                style: ArdiTypography.monoSm(color: timeColor),
              ),
              const SizedBox(width: ArdiSpacing.gutterSm),
              _MiniDockButton(
                icon: Icons.photo_camera,
                iconColor: ArdiColors.primary,
                label: viewModel.shotSavedFeedback ? 'Shot Saved' : 'Shoot',
                backgroundColor: ArdiColors.surfaceContainerHigh,
                borderColor: ArdiColors.outlineVariant,
                foregroundColor: ArdiColors.onSurface,
                onTap: viewModel.captureSnapshot,
              ),
              if (isRecording || isPaused) ...[
                const SizedBox(width: 6),
                _MiniDockButton(
                  icon: isPaused ? Icons.play_arrow : Icons.pause,
                  iconColor: ArdiColors.warning,
                  label: isPaused ? 'Resume' : 'Pause',
                  backgroundColor: ArdiColors.surfaceContainerHigh,
                  borderColor: ArdiColors.warning,
                  foregroundColor: ArdiColors.warning,
                  onTap: viewModel.togglePauseResume,
                ),
              ],
              const SizedBox(width: 6),
              _MiniDockButton(
                icon: isCountdown
                    ? Icons.close
                    : (isRecording || isPaused
                        ? Icons.stop
                        : Icons.fiber_manual_record),
                iconColor: ArdiColors.onRecording,
                label: isCountdown
                    ? 'Cancel'
                    : (isRecording || isPaused ? 'Stop' : 'Record'),
                backgroundColor: ArdiColors.recording,
                foregroundColor: ArdiColors.onRecording,
                onTap: viewModel.toggleRecording,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HudPillButton extends StatelessWidget {
  const _HudPillButton({
    required this.icon,
    required this.iconColor,
    required this.label,
    this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final pill = Container(
      padding: const EdgeInsets.symmetric(
        horizontal: ArdiSpacing.gutterMd,
        vertical: 4,
      ),
      decoration: BoxDecoration(
        color: ArdiColors.surfaceContainerLowest.withValues(alpha: 0.90),
        borderRadius: ArdiRadius.fullBorder,
        border: Border.all(color: ArdiColors.outlineVariant, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: iconColor),
          const SizedBox(width: 5),
          Text(label, style: ArdiTypography.monoSm(color: ArdiColors.onSurface)),
        ],
      ),
    );
    if (onTap == null) return pill;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(onTap: onTap, child: pill),
    );
  }
}

class _MiniDockButton extends StatelessWidget {
  const _MiniDockButton({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.backgroundColor,
    required this.foregroundColor,
    this.borderColor,
    required this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final String label;
  final Color backgroundColor;
  final Color foregroundColor;
  final Color? borderColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: backgroundColor,
            borderRadius: ArdiRadius.fullBorder,
            border: borderColor != null
                ? Border.all(color: borderColor!, width: 1)
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: iconColor),
              const SizedBox(width: 4),
              Text(
                label,
                style: ArdiTypography.labelSm(color: foregroundColor),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
