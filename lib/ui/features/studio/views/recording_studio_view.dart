import 'package:flutter/material.dart';

import '../../../../domain/models/studio_config.dart';
import '../../../core/theme/ardi_colors.dart';
import '../../../core/theme/ardi_tokens.dart';
import '../../../core/theme/ardi_typography.dart';
import '../../../core/widgets/ardi_components.dart';
import '../../../core/widgets/ardi_window_title_bar.dart';
import '../view_models/studio_view_model.dart';
import '../widgets/layer_settings_inspector.dart';
import '../widgets/layer_stack_panel.dart';
import '../widgets/live_stage_canvas.dart';
import '../widgets/quick_sources_modal.dart';
import '../widgets/timestamps_card.dart';
import '../widgets/tutorials_modal.dart';

/// Screen 1: Recording Studio (`RecordingStudio.html`).
class RecordingStudioView extends StatelessWidget {
  const RecordingStudioView({
    super.key,
    required this.viewModel,
    required this.onOpenSources,
    required this.onOpenPreviewExport,
    required this.onOpenTakesLibrary,
  });

  final StudioViewModel viewModel;
  final VoidCallback onOpenSources;
  final VoidCallback onOpenPreviewExport;
  final VoidCallback onOpenTakesLibrary;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) {
        return Scaffold(
          backgroundColor: ArdiColors.background,
          body: Column(
            children: [
              const ArdiWindowTitleBar(screenTitle: 'Recording Studio'),
              _BroadcastHeaderShell(
                viewModel: viewModel,
                onOpenSourcesModal: () => showQuickSourcesModal(
                  context: context,
                  viewModel: viewModel,
                  onOpenFullSettings: onOpenSources,
                ),
                onOpenPreviewExport: onOpenPreviewExport,
                onOpenTakesLibrary: onOpenTakesLibrary,
                onOpenTutorials: () => showTutorialsModal(context),
              ),
              if (viewModel.bannerMessage != null)
                _StudioStatusBanner(
                  message: viewModel.bannerMessage!,
                  isError: viewModel.bannerIsError,
                  onDismiss: viewModel.clearBanner,
                ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: ArdiSpacing.pageMargin,
                    vertical: ArdiSpacing.gutterXl,
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1440),
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final isWide = constraints.maxWidth >= 980;
                          final stageColumn = Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              LiveStageCanvas(viewModel: viewModel),
                              const SizedBox(height: ArdiSpacing.gutterLg),
                              _QuickLayerSummaryStrip(viewModel: viewModel),
                              const SizedBox(height: ArdiSpacing.gutterLg),
                              TimestampsCard(viewModel: viewModel),
                            ],
                          );

                          final inspectorColumn = Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              LayerStackPanel(viewModel: viewModel),
                              const SizedBox(height: ArdiSpacing.gutterLg),
                              LayerSettingsInspector(viewModel: viewModel),
                            ],
                          );

                          if (isWide) {
                            return Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(flex: 8, child: stageColumn),
                                const SizedBox(width: ArdiSpacing.gutterXl),
                                Expanded(flex: 4, child: inspectorColumn),
                              ],
                            );
                          }

                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              stageColumn,
                              const SizedBox(height: ArdiSpacing.gutterXl),
                              inspectorColumn,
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
}

class _BroadcastHeaderShell extends StatelessWidget {
  const _BroadcastHeaderShell({
    required this.viewModel,
    required this.onOpenSourcesModal,
    required this.onOpenPreviewExport,
    required this.onOpenTakesLibrary,
    required this.onOpenTutorials,
  });

  final StudioViewModel viewModel;
  final VoidCallback onOpenSourcesModal;
  final VoidCallback onOpenPreviewExport;
  final VoidCallback onOpenTakesLibrary;
  final VoidCallback onOpenTutorials;

  @override
  Widget build(BuildContext context) {
    final recState = viewModel.recordingState;
    final isRecording = recState == StudioRecordingState.recording;
    final isPaused = recState == StudioRecordingState.paused;
    final isCountdown = recState == StudioRecordingState.countdown;
    final isFinalizing = recState == StudioRecordingState.finalizing;

    final (Color dotColor, String stateLabel, Color stateTextColor) =
        switch (recState) {
      StudioRecordingState.recording => (
          ArdiColors.recording,
          'REC',
          ArdiColors.recording,
        ),
      StudioRecordingState.paused => (
          ArdiColors.warning,
          'PAUSED',
          ArdiColors.warning,
        ),
      StudioRecordingState.countdown => (
          ArdiColors.warning,
          'COUNTDOWN',
          ArdiColors.warning,
        ),
      StudioRecordingState.finalizing => (
          ArdiColors.primary,
          'SAVING',
          ArdiColors.primary,
        ),
      StudioRecordingState.idle => (
          ArdiColors.outline,
          'STANDBY',
          ArdiColors.onSurfaceVariant,
        ),
    };

    final recordButtonLabel = switch (recState) {
      StudioRecordingState.idle => 'Start Recording',
      StudioRecordingState.countdown => 'Cancel (${viewModel.countdownLeft}s)',
      StudioRecordingState.recording ||
      StudioRecordingState.paused =>
        'Stop Recording',
      StudioRecordingState.finalizing => 'Finalizing...',
    };

    return Container(
      decoration: const BoxDecoration(
        color: ArdiColors.surface,
        border: Border(
          bottom: BorderSide(color: ArdiColors.outlineVariant, width: 1),
        ),
      ),
      child: Column(
        children: [
          // Top Studio Bar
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
                  flex: 4,
                  child: Row(
                    children: [
                      Container(
                        width: 32,
                        height: 32,
                        decoration: const BoxDecoration(
                          color: ArdiColors.primary,
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: const Icon(
                          Icons.radio_button_checked,
                          size: 18,
                          color: ArdiColors.onPrimary,
                        ),
                      ),
                      const SizedBox(width: ArdiSpacing.gutterMd),
                      Text('Ardi Studio', style: ArdiTypography.headlineMd()),
                      const SizedBox(width: ArdiSpacing.gutterSm),
                      Flexible(
                        child: Text(
                          viewModel.activeSource != null
                              ? '${viewModel.activeSource!.tag} · ${viewModel.activeSource!.resolutionLabel}'
                              : 'LIVE LAPTOP STUDIO',
                          style: ArdiTypography.monoSm(),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: ArdiSpacing.gutterSm),
                Flexible(
                  flex: 8,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ArdiStatusBadge(
                          label: viewModel.deviceConfig.resolutionPreset.badge,
                        ),
                        const SizedBox(width: ArdiSpacing.gutterSm),
                        ArdiPillButton(
                          label: 'Preview & Export',
                          icon: Icons.movie_edit,
                          iconColor: ArdiColors.primary,
                          compact: true,
                          onPressed: onOpenPreviewExport,
                        ),
                        const SizedBox(width: ArdiSpacing.gutterSm),
                        ArdiPillButton(
                          label: 'Takes Library',
                          icon: Icons.video_library,
                          iconColor: ArdiColors.tertiary,
                          compact: true,
                          onPressed: onOpenTakesLibrary,
                        ),
                        const SizedBox(width: ArdiSpacing.gutterSm),
                        ArdiPillButton(
                          label: 'Sources',
                          icon: Icons.cast_connected,
                          iconColor: ArdiColors.secondary,
                          compact: true,
                          onPressed: onOpenSourcesModal,
                        ),
                        const SizedBox(width: ArdiSpacing.gutterSm),
                        ArdiIconButton(
                          icon: Icons.help_outline,
                          tooltip: 'Tutorials',
                          onPressed: onOpenTutorials,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Secondary Live Transport & Telemetry Strip
          Container(
            color: ArdiColors.surfaceContainerLow,
            padding: const EdgeInsets.symmetric(
              horizontal: ArdiSpacing.pageMargin,
              vertical: ArdiSpacing.gutterSm,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Timecode + Dual-Channel Audio Meters
                Flexible(
                  flex: 5,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: dotColor,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: ArdiSpacing.gutterSm),
                        Text(
                          stateLabel,
                          style: ArdiTypography.monoSm(color: stateTextColor),
                        ),
                        const SizedBox(width: ArdiSpacing.gutterSm),
                        Text(
                          viewModel.formattedTimecode,
                          style: ArdiTypography.monoLg(),
                        ),
                        const SizedBox(width: ArdiSpacing.gutterXl),
                        Container(
                          height: 20,
                          width: 1,
                          color: ArdiColors.outlineVariant,
                        ),
                        const SizedBox(width: ArdiSpacing.gutterLg),
                        _AudioMeterWidget(
                          icon: Icons.mic,
                          iconColor: ArdiColors.success,
                          label: 'MIC',
                          level: viewModel.micMeterLevel,
                          bands: viewModel.micSpectrumBands,
                          dbText: '${viewModel.micDbReadout} dB',
                          barColor: viewModel.micMeterLevel > 0.85
                              ? ArdiColors.error
                              : (viewModel.micMeterLevel > 0.68
                                  ? ArdiColors.warning
                                  : ArdiColors.success),
                          barWidth: 74,
                        ),
                        const SizedBox(width: ArdiSpacing.gutterMd),
                        _AudioMeterWidget(
                          icon: Icons.volume_up,
                          iconColor: ArdiColors.primary,
                          label: 'SYS',
                          level: viewModel.sysMeterLevel,
                          bands: viewModel.sysSpectrumBands,
                          dbText: '${viewModel.sysDbReadout} dB',
                          barColor: viewModel.sysMeterLevel > 0.85
                              ? ArdiColors.error
                              : ArdiColors.primary,
                          barWidth: 64,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: ArdiSpacing.gutterSm),

                // Primary Transport Controls
                Flexible(
                  flex: 6,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ArdiPillButton(
                          label: viewModel.countdownEnabled
                              ? '3s Countdown: ON'
                              : 'Countdown: OFF',
                          icon: Icons.timer,
                          variant: viewModel.countdownEnabled
                              ? ArdiButtonVariant.primaryTinted
                              : ArdiButtonVariant.secondary,
                          compact: true,
                          enabled: recState == StudioRecordingState.idle,
                          onPressed: viewModel.toggleCountdownEnabled,
                        ),
                        const SizedBox(width: ArdiSpacing.gutterSm),
                        ArdiPillButton(
                          label: 'Reset Framing',
                          icon: Icons.center_focus_strong,
                          compact: true,
                          onPressed: viewModel.resetFraming,
                        ),
                        if (isRecording || isPaused) ...[
                          const SizedBox(width: ArdiSpacing.gutterSm),
                          ArdiPillButton(
                            label: isPaused ? 'Resume' : 'Pause',
                            icon: isPaused ? Icons.play_arrow : Icons.pause,
                            variant: ArdiButtonVariant.warningOutline,
                            compact: true,
                            onPressed: viewModel.togglePauseResume,
                          ),
                        ],
                        const SizedBox(width: ArdiSpacing.gutterSm),
                        ArdiPillButton(
                          label: recordButtonLabel,
                          icon: isCountdown
                              ? Icons.close
                              : (isRecording || isPaused
                                  ? Icons.stop
                                  : Icons.fiber_manual_record),
                          variant: ArdiButtonVariant.recording,
                          enabled: !isFinalizing,
                          onPressed: viewModel.toggleRecording,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AudioMeterWidget extends StatelessWidget {
  const _AudioMeterWidget({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.level,
    required this.bands,
    required this.dbText,
    required this.barColor,
    required this.barWidth,
  });

  final IconData icon;
  final Color iconColor;
  final String label;
  final double level;
  final List<double> bands;
  final String dbText;
  final Color barColor;
  final double barWidth;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: iconColor),
        const SizedBox(width: 5),
        Text(label, style: ArdiTypography.monoSm()),
        const SizedBox(width: 6),
        // Live 6-bar waveform / frequency visualizer
        SizedBox(
          height: 16,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: List.generate(6, (idx) {
              final raw = idx < bands.length ? bands[idx] : 0.0;
              final h = (2.5 + raw.clamp(0.0, 1.0) * 13.5);
              return Padding(
                padding: const EdgeInsets.only(right: 2),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 55),
                  width: 3,
                  height: h,
                  decoration: BoxDecoration(
                    color: raw > 0.04 ? barColor : ArdiColors.surfaceContainerHighest,
                    borderRadius: ArdiRadius.fullBorder,
                  ),
                ),
              );
            }),
          ),
        ),
        const SizedBox(width: 5),
        Container(
          width: barWidth,
          height: 8,
          decoration: BoxDecoration(
            color: ArdiColors.surfaceContainerHighest,
            borderRadius: ArdiRadius.fullBorder,
          ),
          clipBehavior: Clip.antiAlias,
          alignment: Alignment.centerLeft,
          child: AnimatedFractionallySizedBox(
            duration: const Duration(milliseconds: 60),
            widthFactor: level.clamp(0.0, 1.0),
            child: Container(
              decoration: BoxDecoration(
                color: barColor,
                borderRadius: ArdiRadius.fullBorder,
              ),
            ),
          ),
        ),
        const SizedBox(width: 6),
        SizedBox(
          width: 58,
          child: Text(
            dbText,
            style: ArdiTypography.monoSm(color: ArdiColors.onSurface),
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.visible,
          ),
        ),
      ],
    );
  }
}

class _QuickLayerSummaryStrip extends StatelessWidget {
  const _QuickLayerSummaryStrip({required this.viewModel});

  final StudioViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final cam = viewModel.cameraConfig;
    final sound = viewModel.soundConfig;
    final dev = viewModel.deviceConfig;

    return Row(
      children: [
        Expanded(
          child: _SummaryChipCard(
            icon: Icons.account_circle,
            iconColor: ArdiColors.primary,
            title: 'Camera Circle',
            meta: '${cam.diameterPx} PX · ${cam.anchor.summaryLabel}',
            onTap: () => viewModel.selectLayer(StudioLayerType.camera),
          ),
        ),
        const SizedBox(width: ArdiSpacing.gutterMd),
        Expanded(
          child: _SummaryChipCard(
            icon: Icons.graphic_eq,
            iconColor: ArdiColors.success,
            title: 'Sound Mix',
            meta: 'MIC ${sound.gainLabel} · SYS ${sound.systemMixLevel}%',
            onTap: () => viewModel.selectLayer(StudioLayerType.sound),
          ),
        ),
        const SizedBox(width: ArdiSpacing.gutterMd),
        Expanded(
          child: _SummaryChipCard(
            icon: Icons.cast,
            iconColor: ArdiColors.tertiary,
            title: 'Device Capture',
            meta: dev.resolutionPreset.badge,
            onTap: () => viewModel.selectLayer(StudioLayerType.device),
          ),
        ),
      ],
    );
  }
}

class _SummaryChipCard extends StatelessWidget {
  const _SummaryChipCard({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.meta,
    required this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String meta;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: ArdiRadius.mdBorder,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: ArdiSpacing.gutterLg,
          vertical: ArdiSpacing.gutterMd,
        ),
        decoration: BoxDecoration(
          color: ArdiColors.surfaceContainerLow,
          borderRadius: ArdiRadius.mdBorder,
          border: Border.all(color: ArdiColors.outlineVariant),
        ),
        child: Row(
          children: [
            Icon(icon, size: 18, color: iconColor),
            const SizedBox(width: ArdiSpacing.gutterSm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: ArdiTypography.labelLg(),
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    meta,
                    style: ArdiTypography.monoSm(),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StudioStatusBanner extends StatelessWidget {
  const _StudioStatusBanner({
    required this.message,
    required this.isError,
    required this.onDismiss,
  });

  final String message;
  final bool isError;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final accent = isError ? ArdiColors.error : ArdiColors.primary;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: ArdiSpacing.pageMargin,
        vertical: ArdiSpacing.gutterSm,
      ),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.12),
        border: Border(
          bottom: BorderSide(color: accent.withValues(alpha: 0.45)),
        ),
      ),
      child: Row(
        children: [
          Icon(
            isError ? Icons.error_outline : Icons.info_outline,
            size: 16,
            color: accent,
          ),
          const SizedBox(width: ArdiSpacing.gutterSm),
          Expanded(
            child: Text(
              message,
              style: ArdiTypography.bodySm(color: ArdiColors.onSurface),
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            iconSize: 16,
            color: ArdiColors.onSurfaceVariant,
            icon: const Icon(Icons.close),
            onPressed: onDismiss,
          ),
        ],
      ),
    );
  }
}
