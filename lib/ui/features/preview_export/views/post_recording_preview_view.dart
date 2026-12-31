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

        return Scaffold(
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
        );
      },
    );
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
        '${formatMmSs(vm.playbackSeconds)} / ${formatMmSs(settings.trimmedDurationSeconds)}';

    final leftFrac = (settings.trimStartSeconds / rawSec).clamp(0.0, 0.92);
    final widthFrac =
        (settings.trimmedDurationSeconds / rawSec).clamp(0.08, 1.0 - leftFrac);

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

    final stageFrame = Container(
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
          const SizedBox(height: ArdiSpacing.gutterLg),

          // Transport Playback Bar
          Container(
            padding: const EdgeInsets.only(bottom: ArdiSpacing.gutterMd),
            decoration: const BoxDecoration(
              border: Border(
                bottom: BorderSide(color: ArdiColors.outlineVariant),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    ArdiPillButton(
                      label: vm.isPlaying ? 'Pause Preview' : 'Play Preview',
                      icon: vm.isPlaying ? Icons.pause : Icons.play_arrow,
                      variant: ArdiButtonVariant.primary,
                      compact: true,
                      onPressed: vm.togglePlayPause,
                    ),
                    const SizedBox(width: ArdiSpacing.gutterMd),
                    Text(playheadText, style: ArdiTypography.monoSm()),
                  ],
                ),
                Row(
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
                      onPressed: vm.toggleMute,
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
              Text(
                '${formatMmSs(settings.trimStartSeconds)} — '
                '${formatMmSs(settings.trimEndSeconds)} '
                '(${formatMmSs(settings.trimmedDurationSeconds)})',
                style: ArdiTypography.monoSm(color: ArdiColors.primary),
              ),
            ],
          ),
          const SizedBox(height: ArdiSpacing.gutterSm),

          // Visual Multi-Track Trim Bar (DEVICE / CAMERA / AUDIO)
          Container(
            padding: const EdgeInsets.all(ArdiSpacing.gutterMd),
            decoration: BoxDecoration(
              color: ArdiColors.surfaceContainerLow,
              borderRadius: ArdiRadius.baseBorder,
              border: Border.all(color: ArdiColors.outlineVariant),
            ),
            child: Column(
              children: [
                _TrimTrackRow(
                  label: 'DEVICE',
                  color: ArdiColors.tertiary,
                  leftFraction: leftFrac,
                  widthFraction: widthFrac,
                ),
                const SizedBox(height: 6),
                _TrimTrackRow(
                  label: 'CAMERA',
                  color: ArdiColors.primary,
                  leftFraction: leftFrac,
                  widthFraction: widthFrac,
                ),
                const SizedBox(height: 6),
                _TrimTrackRow(
                  label: 'AUDIO',
                  color: ArdiColors.success,
                  leftFraction: leftFrac,
                  widthFraction: widthFrac,
                ),
              ],
            ),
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
                  onChanged: (v) => vm.setTrimIn(v.round()),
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
                  onChanged: (v) => vm.setTrimOut(v.round()),
                ),
              ),
            ],
          ),
        ],
      ),
    );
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

class _TrimTrackRow extends StatelessWidget {
  const _TrimTrackRow({
    required this.label,
    required this.color,
    required this.leftFraction,
    required this.widthFraction,
  });

  final String label;
  final Color color;
  final double leftFraction;
  final double widthFraction;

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
              final totalW = constraints.maxWidth;
              final barLeft = (leftFraction * totalW).clamp(0.0, totalW);
              final barWidth =
                  (widthFraction * totalW).clamp(12.0, totalW - barLeft);
              return Container(
                height: 10,
                decoration: BoxDecoration(
                  color: ArdiColors.surfaceContainerHighest,
                  borderRadius: ArdiRadius.fullBorder,
                ),
                child: Stack(
                  children: [
                    Positioned(
                      left: barLeft,
                      top: 0,
                      bottom: 0,
                      width: barWidth,
                      child: Container(
                        decoration: BoxDecoration(
                          color: color,
                          borderRadius: ArdiRadius.fullBorder,
                        ),
                      ),
                    ),
                  ],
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
