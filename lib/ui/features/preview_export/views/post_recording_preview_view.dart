import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../../../../domain/models/export_settings.dart';
import '../../../../domain/models/studio_config.dart';
import '../../../core/theme/ardi_colors.dart';
import '../../../core/theme/ardi_tokens.dart';
import '../../../core/theme/ardi_typography.dart';
import '../../../core/widgets/ardi_components.dart';
import '../../../core/widgets/ardi_window_title_bar.dart';
import '../view_models/export_view_model.dart';

/// Screen 3: Post-Recording Preview & Export (`PostRecordingPreview.html`).
class PostRecordingPreviewView extends StatefulWidget {
  const PostRecordingPreviewView({
    super.key,
    required this.viewModel,
    required this.onBackToStudio,
    required this.onOpenTakesLibrary,
  });

  final ExportViewModel viewModel;
  final VoidCallback onBackToStudio;
  final VoidCallback onOpenTakesLibrary;

  @override
  State<PostRecordingPreviewView> createState() =>
      _PostRecordingPreviewViewState();
}

class _PostRecordingPreviewViewState extends State<PostRecordingPreviewView> {
  late final TextEditingController _titleController;
  final FocusNode _shortcutFocusNode = FocusNode();
  String? _lastSyncedTakeId;
  bool _copiedPathFeedback = false;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(
      text: widget.viewModel.settings.title,
    );
    _lastSyncedTakeId = widget.viewModel.currentTake?.id;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _shortcutFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.viewModel;

    return ListenableBuilder(
      listenable: vm,
      builder: (context, _) {
        if (vm.currentTake?.id != _lastSyncedTakeId) {
          _lastSyncedTakeId = vm.currentTake?.id;
          _titleController.text = vm.settings.title;
        }

        final settings = vm.settings;
        final progress = vm.progress;
        final rawSec = vm.rawDurationSeconds.clamp(1, 86400);

        return CallbackShortcuts(
          bindings: <ShortcutActivator, VoidCallback>{
            const SingleActivator(LogicalKeyboardKey.space): () {
              if (!_titleFieldHasFocus()) vm.togglePlayPause();
            },
            const SingleActivator(LogicalKeyboardKey.arrowLeft): () {
              if (!_titleFieldHasFocus()) vm.stepBySeconds(-1);
            },
            const SingleActivator(LogicalKeyboardKey.arrowRight): () {
              if (!_titleFieldHasFocus()) vm.stepBySeconds(1);
            },
            const SingleActivator(LogicalKeyboardKey.arrowLeft, shift: true): () {
              if (!_titleFieldHasFocus()) vm.stepBySeconds(-5);
            },
            const SingleActivator(LogicalKeyboardKey.arrowRight, shift: true): () {
              if (!_titleFieldHasFocus()) vm.stepBySeconds(5);
            },
            const SingleActivator(LogicalKeyboardKey.keyI): () {
              if (!_titleFieldHasFocus()) vm.setTrimInAtPlayhead();
            },
            const SingleActivator(LogicalKeyboardKey.keyO): () {
              if (!_titleFieldHasFocus()) vm.setTrimOutAtPlayhead();
            },
          },
          child: Focus(
            focusNode: _shortcutFocusNode,
            autofocus: true,
            child: Scaffold(
              backgroundColor: ArdiColors.background,
              body: Column(
                children: [
                  const ArdiWindowTitleBar(
                    screenTitle: 'Post-Recording Preview & Export',
                  ),
                  _buildHeader(vm, settings, progress, rawSec),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(
                        horizontal: ArdiSpacing.pageMargin,
                        vertical: ArdiSpacing.gutterXl,
                      ),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 1360),
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              final isWide = constraints.maxWidth >= 980;
                              final left = _buildPlaybackAndTrimCard(
                                vm,
                                settings,
                                rawSec,
                              );
                              final right = _buildExportSettingsCard(
                                vm,
                                settings,
                                progress,
                              );

                              if (isWide) {
                                return Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(flex: 8, child: left),
                                    const SizedBox(width: ArdiSpacing.gutterXl),
                                    Expanded(flex: 4, child: right),
                                  ],
                                );
                              }
                              return Column(
                                children: [
                                  left,
                                  const SizedBox(height: ArdiSpacing.gutterXl),
                                  right,
                                ],
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  bool _titleFieldHasFocus() {
    final focused = FocusManager.instance.primaryFocus;
    return focused != null &&
        focused != _shortcutFocusNode &&
        focused.context?.widget is EditableText;
  }

  Widget _buildHeader(
    ExportViewModel vm,
    ExportSettings settings,
    RenderProgress progress,
    int rawSec,
  ) {
    final (Color statusColor, String statusText) = switch (progress.status) {
      RenderStatus.rendering => (
          ArdiColors.primary,
          'RENDERING ${progress.percent}%',
        ),
      RenderStatus.completed => (ArdiColors.success, 'EXPORT COMPLETE'),
      RenderStatus.failed || RenderStatus.cancelled => (
          ArdiColors.error,
          'EXPORT FAILED',
        ),
      RenderStatus.idle => (ArdiColors.success, 'READY TO EXPORT'),
    };

    final takeCode = vm.currentTake?.takeCode ?? 'TAKE 01';

    return Container(
      decoration: const BoxDecoration(
        color: ArdiColors.surface,
        border: Border(
          bottom: BorderSide(color: ArdiColors.outlineVariant, width: 1),
        ),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: ArdiSpacing.pageMargin,
              vertical: ArdiSpacing.gutterSm,
            ),
            decoration: const BoxDecoration(
              border: Border(
                bottom: BorderSide(color: ArdiColors.outlineVariant, width: 1),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  flex: 5,
                  child: Row(
                    children: [
                      ArdiPillButton(
                        label: 'Back to Studio',
                        icon: Icons.arrow_back,
                        compact: true,
                        onPressed: widget.onBackToStudio,
                      ),
                      const SizedBox(width: ArdiSpacing.gutterMd),
                      Container(
                        height: 20,
                        width: 1,
                        color: ArdiColors.outlineVariant,
                      ),
                      const SizedBox(width: ArdiSpacing.gutterMd),
                      Flexible(
                        child: Text(
                          'Post-Recording Preview & Export',
                          style: ArdiTypography.headlineMd(),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: ArdiSpacing.gutterSm),
                      Flexible(
                        child: Text(
                          '$takeCode · COMPOSITE RENDER',
                          style: ArdiTypography.monoSm(),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: ArdiSpacing.gutterSm),
                Flexible(
                  flex: 7,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ArdiStatusBadge(
                          label: statusText,
                          textColor: statusColor,
                          dotColor: statusColor,
                          backgroundColor: ArdiColors.surfaceContainerHigh,
                        ),
                        const SizedBox(width: ArdiSpacing.gutterSm),
                        ArdiPillButton(
                          label: 'Takes Library',
                          icon: Icons.video_library,
                          iconColor: ArdiColors.tertiary,
                          compact: true,
                          onPressed: widget.onOpenTakesLibrary,
                        ),
                        const SizedBox(width: ArdiSpacing.gutterSm),
                        ArdiPillButton(
                          label: vm.isExporting
                              ? 'Rendering...'
                              : (progress.status == RenderStatus.completed
                                  ? 'Saved to Takes ✓'
                                  : 'Render & Export'),
                          variant: ArdiButtonVariant.primary,
                          enabled: !vm.isExporting,
                          onPressed: vm.startExport,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Take Telemetry & Reset Trim Strip
          Container(
            color: ArdiColors.surfaceContainerLow,
            padding: const EdgeInsets.symmetric(
              horizontal: ArdiSpacing.pageMargin,
              vertical: ArdiSpacing.gutterSm,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Wrap(
                    spacing: ArdiSpacing.gutterXl,
                    runSpacing: ArdiSpacing.gutterSm,
                    children: [
                      _TelemetryPair(
                        icon: Icons.schedule,
                        iconColor: ArdiColors.primary,
                        label: 'RAW:',
                        value: formatMmSs(rawSec),
                      ),
                      _TelemetryPair(
                        icon: Icons.content_cut,
                        iconColor: ArdiColors.tertiary,
                        label: 'TRIMMED:',
                        value: formatMmSs(settings.trimmedDurationSeconds),
                      ),
                      _TelemetryPair(
                        icon: Icons.storage,
                        iconColor: ArdiColors.success,
                        label: 'EST. SIZE:',
                        value: '${settings.estimatedMegabytes} MB',
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: ArdiSpacing.gutterSm),
                ArdiPillButton(
                  label: 'Reset Trim',
                  icon: Icons.restart_alt,
                  iconColor: ArdiColors.primary,
                  compact: true,
                  onPressed: vm.resetTrim,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlaybackAndTrimCard(
    ExportViewModel vm,
    ExportSettings settings,
    int rawSec,
  ) {
    final takeCode = vm.currentTake?.takeCode ?? 'TAKE 01';
    final stageBadge = '$takeCode · ${settings.resolution.badgeSuffix}';
    final playheadText =
        '${_formatMmSsTenth(vm.playbackMs)} / ${_formatMmSsTenth(vm.totalDurationMs)}';

    final leftFrac = (settings.trimStartSeconds / rawSec).clamp(0.0, 0.94);
    final widthFrac =
        (settings.trimmedDurationSeconds / rawSec).clamp(0.04, 1.0 - leftFrac);
    final playheadFrac = vm.playheadFraction;

    Widget stageContent;
    if (vm.hasLoadedMedia && vm.videoController != null) {
      stageContent = Video(
        controller: vm.videoController!,
        controls: (_) => const SizedBox.shrink(),
        fit: BoxFit.contain,
      );
    } else if (vm.currentTake?.thumbnailPath != null &&
        File(vm.currentTake!.thumbnailPath!).existsSync()) {
      stageContent = Image.file(
        File(vm.currentTake!.thumbnailPath!),
        fit: BoxFit.cover,
      );
    } else {
      stageContent = Container(
        color: ArdiColors.surfaceContainerLowest,
        alignment: Alignment.center,
        padding: const EdgeInsets.all(ArdiSpacing.gutterXl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              vm.currentTake == null
                  ? Icons.videocam_outlined
                  : Icons.movie_outlined,
              size: 40,
              color: ArdiColors.primary,
            ),
            const SizedBox(height: ArdiSpacing.gutterSm),
            Text(
              vm.currentTake == null
                  ? 'Belum ada rekaman aktif'
                  : vm.currentTake!.title,
              style: ArdiTypography.headlineMd(),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            Text(
              vm.currentTake == null
                  ? 'Rekam tampilan layar & webcam laptop terlebih dahulu di Recording Studio.'
                  : 'Siap untuk trim dan render ke MP4 / WebM / MKV.',
              style: ArdiTypography.bodySm(),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

    final stageFrame = MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: vm.togglePlayPause,
        child: Container(
          decoration: BoxDecoration(
            color: ArdiColors.surfaceContainerLowest,
            borderRadius: ArdiRadius.mdBorder,
            border: Border.all(color: ArdiColors.outlineVariant),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            fit: StackFit.expand,
            children: [
              stageContent,
              // Subtle center play icon badge when paused so clicking canvas feels intuitive
              if (!vm.isPlaying && vm.currentTake != null)
                Center(
                  child: Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: ArdiColors.surfaceContainerLowest.withValues(alpha: 0.78),
                      shape: BoxShape.circle,
                      border: Border.all(color: ArdiColors.primary, width: 1.5),
                    ),
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.play_arrow_rounded,
                      size: 32,
                      color: ArdiColors.primary,
                    ),
                  ),
                ),
              Positioned(
                top: ArdiSpacing.gutterSm,
                left: ArdiSpacing.gutterSm,
                child: ArdiStatusBadge(
                  label: stageBadge,
                  backgroundColor:
                      ArdiColors.surfaceContainerLowest.withValues(alpha: 0.90),
                ),
              ),
              Positioned(
                bottom: ArdiSpacing.gutterXs,
                right: ArdiSpacing.gutterXs,
                child: ArdiStatusBadge(
                  label: playheadText,
                  backgroundColor:
                      ArdiColors.surfaceContainerLowest.withValues(alpha: 0.90),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    return ArdiCard(
      padding: const EdgeInsets.all(ArdiSpacing.gutterXl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Adaptive 16:9 or 9:16 Vertical Reels Stage Preview
          Center(
            child: settings.resolution.isVertical
                ? SizedBox(
                    width: 260,
                    child: AspectRatio(aspectRatio: 9 / 16, child: stageFrame),
                  )
                : AspectRatio(aspectRatio: 16 / 9, child: stageFrame),
          ),

          if (vm.playbackError != null) ...[
            const SizedBox(height: ArdiSpacing.gutterSm),
            Text(
              vm.playbackError!,
              style: ArdiTypography.bodySm(color: ArdiColors.error),
            ),
          ],

          const SizedBox(height: ArdiSpacing.gutterMd),

          // Primary Flexible Transport Playback Bar
          Container(
            padding: const EdgeInsets.only(bottom: ArdiSpacing.gutterMd),
            decoration: const BoxDecoration(
              border: Border(
                bottom: BorderSide(color: ArdiColors.outlineVariant),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: ArdiSpacing.gutterSm,
                  runSpacing: ArdiSpacing.gutterSm,
                  children: [
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        ArdiIconButton(
                          icon: Icons.skip_previous_rounded,
                          tooltip: 'Ke Awal (00:00)',
                          size: 32,
                          onPressed: vm.jumpToStart,
                        ),
                        ArdiPillButton(
                          label: '-5s',
                          compact: true,
                          onPressed: () => vm.stepBySeconds(-5),
                        ),
                        ArdiPillButton(
                          label: '-1s',
                          compact: true,
                          onPressed: () => vm.stepBySeconds(-1),
                        ),
                        ArdiPillButton(
                          label: vm.isPlaying ? 'Pause' : 'Play Preview',
                          icon: vm.isPlaying ? Icons.pause : Icons.play_arrow,
                          variant: ArdiButtonVariant.primary,
                          compact: true,
                          onPressed: vm.togglePlayPause,
                        ),
                        ArdiPillButton(
                          label: '+1s',
                          compact: true,
                          onPressed: () => vm.stepBySeconds(1),
                        ),
                        ArdiPillButton(
                          label: '+5s',
                          compact: true,
                          onPressed: () => vm.stepBySeconds(5),
                        ),
                        const SizedBox(width: 4),
                        Text(playheadText, style: ArdiTypography.monoSm()),
                      ],
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ArdiPillButton(
                          label: '${vm.playbackSpeed.toStringAsFixed(1)}×',
                          compact: true,
                          onPressed: vm.cyclePlaybackSpeed,
                        ),
                        const SizedBox(width: ArdiSpacing.gutterSm),
                        ArdiIconButton(
                          icon: vm.isMuted ? Icons.volume_off : Icons.volume_up,
                          tooltip: 'Toggle preview audio',
                          size: 32,
                          onPressed: vm.toggleMute,
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: ArdiSpacing.gutterSm),

                // Scene-Cut Action Strip (Set In / Set Out at Playhead + Loop Trim)
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: ArdiSpacing.gutterSm,
                  runSpacing: ArdiSpacing.gutterSm,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        ArdiPillButton(
                          label: 'Set In di Playhead (I)',
                          icon: Icons.first_page,
                          iconColor: ArdiColors.primary,
                          compact: true,
                          onPressed: vm.setTrimInAtPlayhead,
                        ),
                        ArdiPillButton(
                          label: 'Set Out di Playhead (O)',
                          icon: Icons.last_page,
                          iconColor: ArdiColors.primary,
                          compact: true,
                          onPressed: vm.setTrimOutAtPlayhead,
                        ),
                        ArdiPillButton(
                          label: 'Ke Trim In',
                          icon: Icons.start,
                          compact: true,
                          onPressed: vm.jumpToTrimIn,
                        ),
                        ArdiPillButton(
                          label: vm.loopTrimOnly
                              ? 'Mode: Preview Trim'
                              : 'Mode: Jelajah Penuh',
                          icon: vm.loopTrimOnly ? Icons.repeat_one : Icons.explore,
                          variant: vm.loopTrimOnly
                              ? ArdiButtonVariant.primaryTinted
                              : ArdiButtonVariant.secondary,
                          compact: true,
                          onPressed: vm.toggleLoopTrimOnly,
                        ),
                      ],
                    ),
                    Text(
                      'Spasi: Play/Pause · ←/→: ±1s · I/O: Cut',
                      style: ArdiTypography.monoSm(
                        color: ArdiColors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: ArdiSpacing.gutterLg),

          // Quick Trim Range Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Quick Trim Range', style: ArdiTypography.labelLg()),
              Flexible(
                child: Text(
                  '${formatMmSs(settings.trimStartSeconds)} — '
                  '${formatMmSs(settings.trimEndSeconds)} '
                  '(${formatMmSs(settings.trimmedDurationSeconds)})',
                  style: ArdiTypography.monoSm(color: ArdiColors.primary),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: ArdiSpacing.gutterSm),

          // Interactive Video Scrubber Lane (Lajur Video + Filmstrip + Playhead + Multi-Track)
          _InteractiveVideoTimelineLane(
            totalDurationMs: vm.totalDurationMs,
            playheadFraction: playheadFrac,
            trimLeftFraction: leftFrac,
            trimWidthFraction: widthFrac,
            filmstripFrames: vm.filmstripFrames,
            onScrubFraction: (frac) {
              vm.seekToMs((frac * vm.totalDurationMs).round());
            },
          ),
          const SizedBox(height: ArdiSpacing.gutterMd),

          // Trim In & Trim Out Sliders
          Row(
            children: [
              Expanded(
                child: ArdiSliderField(
                  label: 'Trim In (Start)',
                  valueText: formatMmSs(settings.trimStartSeconds),
                  value: settings.trimStartSeconds.toDouble(),
                  min: 0,
                  max: (rawSec - 1).clamp(1, rawSec).toDouble(),
                  highlightValue: false,
                  onChanged: (v) {
                    vm.setTrimIn(v.round());
                    vm.seekToMs(v.round() * 1000);
                  },
                ),
              ),
              const SizedBox(width: ArdiSpacing.gutterMd),
              Expanded(
                child: ArdiSliderField(
                  label: 'Trim Out (End)',
                  valueText: formatMmSs(settings.trimEndSeconds),
                  value: settings.trimEndSeconds.toDouble(),
                  min: 1,
                  max: rawSec.clamp(1, 86400).toDouble(),
                  highlightValue: false,
                  onChanged: (v) {
                    vm.setTrimOut(v.round());
                    vm.seekToMs(v.round() * 1000);
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _formatMmSsTenth(int ms) {
    final safeMs = ms < 0 ? 0 : ms;
    final totalSec = safeMs ~/ 1000;
    final m = (totalSec ~/ 60).toString().padLeft(2, '0');
    final s = (totalSec % 60).toString().padLeft(2, '0');
    final tenth = (safeMs % 1000) ~/ 100;
    return '$m:$s.$tenth';
  }

  Widget _buildExportSettingsCard(
    ExportViewModel vm,
    ExportSettings settings,
    RenderProgress progress,
  ) {
    final numFmt = NumberFormat('#,###');
    final showProgressBox = progress.status != RenderStatus.idle;

    return ArdiCard(
      padding: const EdgeInsets.all(ArdiSpacing.gutterXl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.only(bottom: ArdiSpacing.gutterMd),
            decoration: const BoxDecoration(
              border: Border(
                bottom: BorderSide(color: ArdiColors.outlineVariant),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Export Settings', style: ArdiTypography.headlineMd()),
                Text(
                  'Container, resolution, and audio stems',
                  style: ArdiTypography.bodySm(),
                ),
              ],
            ),
          ),
          const SizedBox(height: ArdiSpacing.gutterLg),

          Text('Recording Title', style: ArdiTypography.labelSm()),
          const SizedBox(height: ArdiSpacing.gutterXs),
          TextField(
            controller: _titleController,
            style: ArdiTypography.bodyMd(),
            onChanged: vm.updateTitle,
          ),
          const SizedBox(height: ArdiSpacing.gutterMd),

          ArdiDropdownField<ExportContainerFormat>(
            label: 'Container Format',
            value: settings.container,
            items: ExportContainerFormat.values
                .map(
                  (f) => DropdownMenuItem<ExportContainerFormat>(
                    value: f,
                    child: Text(
                      f.label,
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                    ),
                  ),
                )
                .toList(),
            onChanged: (val) {
              if (val != null) vm.updateContainer(val);
            },
          ),
          const SizedBox(height: ArdiSpacing.gutterMd),

          ArdiDropdownField<ExportResolutionPreset>(
            label: 'Output Resolution',
            value: settings.resolution,
            items: ExportResolutionPreset.values
                .map(
                  (r) => DropdownMenuItem<ExportResolutionPreset>(
                    value: r,
                    child: Text(
                      r.label,
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                    ),
                  ),
                )
                .toList(),
            onChanged: (val) {
              if (val != null) vm.updateResolution(val);
            },
          ),
          const SizedBox(height: ArdiSpacing.gutterMd),

          ArdiToggleTile(
            title: 'Include audio stems',
            description: 'Saves separate mic & system WAV files.',
            value: settings.includeAudioStems,
            onChanged: vm.toggleIncludeAudioStems,
          ),
          const SizedBox(height: ArdiSpacing.gutterSm),
          ArdiToggleTile(
            title: 'Normalize to -14 LUFS',
            description: 'Balances voice and app audio levels.',
            value: settings.normalizeLufs,
            onChanged: vm.toggleNormalizeLufs,
          ),
          const SizedBox(height: ArdiSpacing.gutterSm),
          ArdiToggleTile(
            title: 'Mode Cepat (Hardware / Hemat CPU)',
            description:
                'Gunakan akselerasi hardware & preset cepat agar render ringan.',
            value: settings.fastMode,
            onChanged: vm.toggleFastMode,
          ),

          if (showProgressBox) ...[
            const SizedBox(height: ArdiSpacing.gutterMd),
            _RenderProgressBox(
              progress: progress,
              framesText:
                  'frame ${numFmt.format(progress.currentFrame)} / ${numFmt.format(progress.totalFrames)}',
              onCancel: vm.cancelExport,
              onRetry: vm.startExport,
              onViewTakes: widget.onOpenTakesLibrary,
            ),
          ],

          const SizedBox(height: ArdiSpacing.gutterLg),
          const Divider(color: ArdiColors.outlineVariant, height: 1),
          const SizedBox(height: ArdiSpacing.gutterMd),

          ArdiPillButton(
            label: vm.isExporting
                ? 'Rendering Video...'
                : (progress.status == RenderStatus.failed
                    ? 'Render Gagal — Coba Lagi'
                    : 'Render & Export Video'),
            icon: Icons.movie_edit,
            variant: ArdiButtonVariant.primary,
            expand: true,
            enabled: !vm.isExporting,
            onPressed: vm.startExport,
          ),
          const SizedBox(height: ArdiSpacing.gutterSm),
          ArdiPillButton(
            label: _copiedPathFeedback
                ? 'File Path Copied'
                : 'Open Folder / Copy Path',
            icon: Icons.folder_open,
            expand: true,
            onPressed: () async {
              final path =
                  progress.outputPath ?? vm.currentTake?.activeVideoPath;
              if (path != null && path.isNotEmpty) {
                await Clipboard.setData(ClipboardData(text: path));
                setState(() => _copiedPathFeedback = true);
                Future<void>.delayed(const Duration(milliseconds: 1600), () {
                  if (mounted) setState(() => _copiedPathFeedback = false);
                });
              }
              await vm.openExportedFileLocation();
            },
          ),
        ],
      ),
    );
  }
}

class _TelemetryPair extends StatelessWidget {
  const _TelemetryPair({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: iconColor),
        const SizedBox(width: 4),
        Text(label, style: ArdiTypography.monoSm()),
        const SizedBox(width: 4),
        Text(value, style: ArdiTypography.monoSm(color: ArdiColors.onSurface)),
      ],
    );
  }
}

class _InteractiveVideoTimelineLane extends StatelessWidget {
  const _InteractiveVideoTimelineLane({
    required this.totalDurationMs,
    required this.playheadFraction,
    required this.trimLeftFraction,
    required this.trimWidthFraction,
    required this.filmstripFrames,
    required this.onScrubFraction,
  });

  final int totalDurationMs;
  final double playheadFraction;
  final double trimLeftFraction;
  final double trimWidthFraction;
  final List<Uint8List> filmstripFrames;
  final ValueChanged<double> onScrubFraction;

  @override
  Widget build(BuildContext context) {
    final totalSec = (totalDurationMs / 1000.0).ceil().clamp(1, 86400);
    final quarterSec = (totalSec * 0.25).round();
    final halfSec = (totalSec * 0.50).round();
    final threeQuarterSec = (totalSec * 0.75).round();

    return Container(
      padding: const EdgeInsets.all(ArdiSpacing.gutterMd),
      decoration: BoxDecoration(
        color: ArdiColors.surfaceContainerLow,
        borderRadius: ArdiRadius.baseBorder,
        border: Border.all(color: ArdiColors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Timecode Ruler
          Padding(
            padding: const EdgeInsets.only(left: 76, bottom: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('00:00', style: ArdiTypography.monoSm()),
                Text(formatMmSs(quarterSec), style: ArdiTypography.monoSm()),
                Text(formatMmSs(halfSec), style: ArdiTypography.monoSm()),
                Text(formatMmSs(threeQuarterSec), style: ArdiTypography.monoSm()),
                Text(formatMmSs(totalSec), style: ArdiTypography.monoSm()),
              ],
            ),
          ),

          // Interactive Visual Video Filmstrip Lane (click or drag to scrub freely!)
          Row(
            children: [
              SizedBox(
                width: 76,
                child: Text(
                  'VIDEO',
                  style: ArdiTypography.monoSm(color: ArdiColors.primary),
                ),
              ),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final totalW = constraints.maxWidth.clamp(1.0, double.infinity);
                    final keepLeft = (trimLeftFraction * totalW).clamp(0.0, totalW);
                    final keepWidth =
                        (trimWidthFraction * totalW).clamp(12.0, totalW - keepLeft);
                    final keepRight = (keepLeft + keepWidth).clamp(0.0, totalW);
                    final needleX =
                        (playheadFraction * totalW).clamp(0.0, totalW - 2);

                    void handlePos(Offset localPos) {
                      onScrubFraction((localPos.dx / totalW).clamp(0.0, 1.0));
                    }

                    return MouseRegion(
                      cursor: SystemMouseCursors.resizeLeftRight,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTapDown: (d) => handlePos(d.localPosition),
                        onHorizontalDragStart: (d) => handlePos(d.localPosition),
                        onHorizontalDragUpdate: (d) => handlePos(d.localPosition),
                        child: Container(
                          height: 52,
                          decoration: BoxDecoration(
                            color: ArdiColors.surfaceContainerLowest,
                            borderRadius: ArdiRadius.smBorder,
                            border: Border.all(color: ArdiColors.outlineVariant),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              // Extracted scene filmstrip frames across the video lane
                              if (filmstripFrames.isNotEmpty)
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: filmstripFrames
                                      .map(
                                        (bytes) => Expanded(
                                          child: Image.memory(
                                            bytes,
                                            fit: BoxFit.cover,
                                            gaplessPlayback: true,
                                          ),
                                        ),
                                      )
                                      .toList(),
                                )
                              else
                                Center(
                                  child: Text(
                                    'Klik atau geser lajur video untuk melompat ke scene mana saja',
                                    style: ArdiTypography.bodySm(),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),

                              // Dimmed Cut-Out Zone (before Trim In)
                              if (keepLeft > 0)
                                Positioned(
                                  left: 0,
                                  top: 0,
                                  bottom: 0,
                                  width: keepLeft,
                                  child: Container(
                                    color: ArdiColors.background.withValues(alpha: 0.72),
                                  ),
                                ),

                              // Dimmed Cut-Out Zone (after Trim Out)
                              if (keepRight < totalW)
                                Positioned(
                                  left: keepRight,
                                  top: 0,
                                  bottom: 0,
                                  right: 0,
                                  child: Container(
                                    color: ArdiColors.background.withValues(alpha: 0.72),
                                  ),
                                ),

                              // Highlighted Keep Window Border [Trim In .. Trim Out]
                              Positioned(
                                left: keepLeft,
                                top: 0,
                                bottom: 0,
                                width: keepWidth,
                                child: Container(
                                  decoration: BoxDecoration(
                                    border: Border.all(
                                      color: ArdiColors.primary,
                                      width: 2,
                                    ),
                                  ),
                                ),
                              ),

                              // Live White Playhead Needle
                              Positioned(
                                left: needleX,
                                top: 0,
                                bottom: 0,
                                child: IgnorePointer(
                                  child: Container(
                                    width: 2.5,
                                    color: ArdiColors.onSurface,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _TrimTrackRow(
            label: 'DEVICE',
            color: ArdiColors.tertiary,
            leftFraction: trimLeftFraction,
            widthFraction: trimWidthFraction,
            playheadFraction: playheadFraction,
            onScrubFraction: onScrubFraction,
          ),
          const SizedBox(height: 6),
          _TrimTrackRow(
            label: 'CAMERA',
            color: ArdiColors.primary,
            leftFraction: trimLeftFraction,
            widthFraction: trimWidthFraction,
            playheadFraction: playheadFraction,
            onScrubFraction: onScrubFraction,
          ),
          const SizedBox(height: 6),
          _TrimTrackRow(
            label: 'AUDIO',
            color: ArdiColors.success,
            leftFraction: trimLeftFraction,
            widthFraction: trimWidthFraction,
            playheadFraction: playheadFraction,
            onScrubFraction: onScrubFraction,
          ),
        ],
      ),
    );
  }
}

class _TrimTrackRow extends StatelessWidget {
  const _TrimTrackRow({
    required this.label,
    required this.color,
    required this.leftFraction,
    required this.widthFraction,
    required this.playheadFraction,
    required this.onScrubFraction,
  });

  final String label;
  final Color color;
  final double leftFraction;
  final double widthFraction;
  final double playheadFraction;
  final ValueChanged<double> onScrubFraction;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 76,
          child: Text(label, style: ArdiTypography.monoSm()),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final totalW = constraints.maxWidth.clamp(1.0, double.infinity);
              final barLeft = (leftFraction * totalW).clamp(0.0, totalW);
              final barWidth =
                  (widthFraction * totalW).clamp(12.0, totalW - barLeft);
              final needleX =
                  (playheadFraction * totalW).clamp(0.0, totalW - 2);

              return MouseRegion(
                cursor: SystemMouseCursors.click,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (d) =>
                      onScrubFraction((d.localPosition.dx / totalW).clamp(0.0, 1.0)),
                  onHorizontalDragUpdate: (d) =>
                      onScrubFraction((d.localPosition.dx / totalW).clamp(0.0, 1.0)),
                  child: Container(
                    height: 12,
                    decoration: BoxDecoration(
                      color: ArdiColors.surfaceContainerHighest,
                      borderRadius: ArdiRadius.fullBorder,
                    ),
                    child: Stack(
                      children: [
                        Positioned(
                          left: barLeft,
                          top: 1,
                          bottom: 1,
                          width: barWidth,
                          child: Container(
                            decoration: BoxDecoration(
                              color: color,
                              borderRadius: ArdiRadius.fullBorder,
                            ),
                          ),
                        ),
                        Positioned(
                          left: needleX,
                          top: 0,
                          bottom: 0,
                          child: IgnorePointer(
                            child: Container(
                              width: 2,
                              color: ArdiColors.onSurface,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _RenderProgressBox extends StatelessWidget {
  const _RenderProgressBox({
    required this.progress,
    required this.framesText,
    required this.onCancel,
    required this.onRetry,
    required this.onViewTakes,
  });

  final RenderProgress progress;
  final String framesText;
  final VoidCallback onCancel;
  final VoidCallback onRetry;
  final VoidCallback onViewTakes;

  @override
  Widget build(BuildContext context) {
    final accent = switch (progress.status) {
      RenderStatus.completed => ArdiColors.success,
      RenderStatus.failed || RenderStatus.cancelled => ArdiColors.error,
      _ => ArdiColors.primary,
    };

    return Container(
      padding: const EdgeInsets.all(ArdiSpacing.gutterMd),
      decoration: BoxDecoration(
        color: ArdiColors.surfaceContainerLow,
        borderRadius: ArdiRadius.baseBorder,
        border: Border.all(color: ArdiColors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: accent,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        progress.stageLabel,
                        style: ArdiTypography.labelSm(
                          color: ArdiColors.onSurface,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                '${progress.percent}%',
                style: ArdiTypography.monoSm(color: accent),
              ),
            ],
          ),
          const SizedBox(height: ArdiSpacing.gutterSm),
          ClipRRect(
            borderRadius: ArdiRadius.fullBorder,
            child: LinearProgressIndicator(
              value: (progress.percent / 100.0).clamp(0.0, 1.0),
              minHeight: 8,
              backgroundColor: ArdiColors.surfaceContainerHighest,
              valueColor: AlwaysStoppedAnimation<Color>(accent),
            ),
          ),
          const SizedBox(height: ArdiSpacing.gutterSm),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  framesText,
                  style: ArdiTypography.monoSm(),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: ArdiSpacing.gutterSm),
              Text(progress.etaDisplay, style: ArdiTypography.monoSm()),
            ],
          ),
          if (progress.status == RenderStatus.rendering) ...[
            const SizedBox(height: ArdiSpacing.gutterSm),
            const Divider(color: ArdiColors.outlineVariant, height: 1),
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: onCancel,
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  'Batalkan Render',
                  style: ArdiTypography.monoSm(color: ArdiColors.error),
                ),
              ),
            ),
          ],
          if (progress.status == RenderStatus.completed) ...[
            const SizedBox(height: ArdiSpacing.gutterSm),
            Container(
              padding: const EdgeInsets.all(ArdiSpacing.gutterSm),
              decoration: BoxDecoration(
                color: ArdiColors.success.withValues(alpha: 0.1),
                borderRadius: ArdiRadius.baseBorder,
                border: Border.all(
                  color: ArdiColors.success.withValues(alpha: 0.4),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.check_circle,
                    size: 18,
                    color: ArdiColors.success,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Render Berhasil',
                          style: ArdiTypography.labelSm(
                            color: ArdiColors.success,
                          ),
                        ),
                        Text(
                          'Tersimpan ke Takes & Recordings Library',
                          style: ArdiTypography.bodySm(),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: onViewTakes,
                    child: Text(
                      'View Takes →',
                      style: ArdiTypography.monoSm(color: ArdiColors.success),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (progress.status == RenderStatus.failed ||
              progress.status == RenderStatus.cancelled) ...[
            const SizedBox(height: ArdiSpacing.gutterSm),
            Container(
              padding: const EdgeInsets.all(ArdiSpacing.gutterSm),
              decoration: BoxDecoration(
                color: ArdiColors.error.withValues(alpha: 0.1),
                borderRadius: ArdiRadius.baseBorder,
                border: Border.all(
                  color: ArdiColors.error.withValues(alpha: 0.4),
                ),
              ),
              child: Row(
                children: [
                  const Icon(Icons.error, size: 18, color: ArdiColors.error),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Render Gagal',
                          style: ArdiTypography.labelSm(color: ArdiColors.error),
                        ),
                        Text(
                          progress.errorMessage ??
                              'Encoder hardware terputus atau berkas sumber tidak valid.',
                          style: ArdiTypography.bodySm(),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: onRetry,
                    child: Text(
                      'Coba Lagi',
                      style: ArdiTypography.monoSm(color: ArdiColors.error),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
