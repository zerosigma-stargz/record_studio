import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../../domain/models/capture_source.dart';
import '../../../../domain/models/studio_config.dart';
import '../../../core/theme/ardi_colors.dart';
import '../../../core/theme/ardi_tokens.dart';
import '../../../core/theme/ardi_typography.dart';
import '../../../core/widgets/ardi_components.dart';
import '../../../core/widgets/ardi_window_title_bar.dart';
import '../../studio/view_models/studio_view_model.dart';

/// Screen 2: Device Display Selection (`DeviceDisplaySelection.html`).
class DeviceDisplaySelectionView extends StatefulWidget {
  const DeviceDisplaySelectionView({
    super.key,
    required this.studioViewModel,
    required this.onBackToStudio,
  });

  final StudioViewModel studioViewModel;
  final VoidCallback onBackToStudio;

  @override
  State<DeviceDisplaySelectionView> createState() =>
      _DeviceDisplaySelectionViewState();
}

class _DeviceDisplaySelectionViewState
    extends State<DeviceDisplaySelectionView> {
  String _filter = 'all';
  bool _appliedFeedback = false;

  @override
  Widget build(BuildContext context) {
    final vm = widget.studioViewModel;

    return ListenableBuilder(
      listenable: vm,
      builder: (context, _) {
        final filteredSources = vm.availableSources.where((s) {
          if (_filter == 'all') return true;
          return s.category.id == _filter;
        }).toList();
        final active = vm.activeSource;
        final dev = vm.deviceConfig;

        return Scaffold(
          backgroundColor: ArdiColors.background,
          body: Column(
            children: [
              const ArdiWindowTitleBar(screenTitle: 'Device Display Selection'),
              _buildHeader(vm, active, dev),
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
                          final grid = _buildSourceGrid(
                            filteredSources,
                            active,
                            vm,
                            constraints.maxWidth >= 640 ? 2 : 1,
                          );
                          final settings = _buildCalibrationPanel(vm, active, dev);

                          if (isWide) {
                            return Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(flex: 8, child: grid),
                                const SizedBox(width: ArdiSpacing.gutterXl),
                                Expanded(flex: 4, child: settings),
                              ],
                            );
                          }
                          return Column(
                            children: [
                              grid,
                              const SizedBox(height: ArdiSpacing.gutterXl),
                              settings,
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
    StudioViewModel vm,
    CaptureSource? active,
    DeviceLayerConfig dev,
  ) {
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
                  flex: 7,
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
                          'Device Display Selection',
                          style: ArdiTypography.headlineMd(),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: ArdiSpacing.gutterSm),
                      Flexible(
                        child: Text(
                          'DEVICE CAPTURE LAYER · SOURCE PICKER',
                          style: ArdiTypography.monoSm(),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: ArdiSpacing.gutterSm),
                Flexible(
                  flex: 5,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ArdiPillButton(
                          label: vm.isScanningDevices
                              ? 'Scanning...'
                              : 'Rescan Devices',
                          icon: Icons.refresh,
                          iconColor: ArdiColors.primary,
                          enabled: !vm.isScanningDevices,
                          onPressed: () => vm.rescanDevices(startWebcam: true),
                        ),
                        const SizedBox(width: ArdiSpacing.gutterSm),
                        ArdiPillButton(
                          label: _appliedFeedback
                              ? 'Source Applied'
                              : 'Use Selected Source',
                          variant: ArdiButtonVariant.primary,
                          onPressed: () {
                            setState(() => _appliedFeedback = true);
                            Future<void>.delayed(
                              const Duration(milliseconds: 500),
                              () {
                                if (mounted) widget.onBackToStudio();
                              },
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Filter Tabs & Active Telemetry Strip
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
                    spacing: ArdiSpacing.gutterXs,
                    runSpacing: ArdiSpacing.gutterXs,
                    children: [
                      _FilterPill(
                        label: 'All Sources',
                        selected: _filter == 'all',
                        onTap: () => setState(() => _filter = 'all'),
                      ),
                      _FilterPill(
                        label: 'Displays',
                        selected: _filter == 'display',
                        onTap: () => setState(() => _filter = 'display'),
                      ),
                      _FilterPill(
                        label: 'Windows',
                        selected: _filter == 'window',
                        onTap: () => setState(() => _filter = 'window'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: ArdiSpacing.gutterSm),
                Flexible(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${vm.availableSources.length} SOURCES',
                          style: ArdiTypography.monoSm(),
                        ),
                        const SizedBox(width: ArdiSpacing.gutterMd),
                        Container(
                          height: 16,
                          width: 1,
                          color: ArdiColors.outlineVariant,
                        ),
                        const SizedBox(width: ArdiSpacing.gutterMd),
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: active != null
                                ? ArdiColors.tertiary
                                : ArdiColors.outline,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          (active?.name ?? 'NO SOURCE').toUpperCase(),
                          style: ArdiTypography.monoSm(color: ArdiColors.onSurface),
                        ),
                        const SizedBox(width: ArdiSpacing.gutterMd),
                        Text(
                          dev.resolutionPreset.badge,
                          style: ArdiTypography.monoSm(color: ArdiColors.primary),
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

  Widget _buildSourceGrid(
    List<CaptureSource> sources,
    CaptureSource? active,
    StudioViewModel vm,
    int crossAxisCount,
  ) {
    if (sources.isEmpty) {
      return ArdiCard(
        padding: const EdgeInsets.all(ArdiSpacing.section),
        child: Center(
          child: Column(
            children: [
              const Icon(
                Icons.desktop_access_disabled,
                size: 36,
                color: ArdiColors.onSurfaceVariant,
              ),
              const SizedBox(height: ArdiSpacing.gutterSm),
              Text(
                'Tidak ada sumber untuk filter ini',
                style: ArdiTypography.titleSm(),
              ),
              const SizedBox(height: 4),
              Text(
                'Klik Rescan Devices untuk mendeteksi layar atau jendela Windows yang sedang terbuka.',
                style: ArdiTypography.bodySm(),
              ),
            ],
          ),
        ),
      );
    }

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: crossAxisCount,
        crossAxisSpacing: ArdiSpacing.gutterLg,
        mainAxisSpacing: ArdiSpacing.gutterLg,
        childAspectRatio: 1.32,
      ),
      itemCount: sources.length,
      itemBuilder: (context, index) {
        final source = sources[index];
        final isSelected = source.id == active?.id;

        return MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            onTap: () => vm.selectCaptureSource(source.id),
            child: AnimatedContainer(
              duration: ArdiMotion.stateChange,
              padding: const EdgeInsets.all(ArdiSpacing.gutterLg),
              decoration: BoxDecoration(
                color: isSelected
                    ? ArdiColors.surfaceContainerHigh
                    : ArdiColors.surfaceContainerLow,
                borderRadius: ArdiRadius.lgBorder,
                border: Border.all(
                  color: isSelected
                      ? ArdiColors.primary
                      : ArdiColors.outlineVariant,
                  width: isSelected ? 1.5 : 1,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: _SourcePreviewThumbnail(
                      source: source,
                      livePreviewBytes: vm.previewForSource(source.id),
                    ),
                  ),
                  const SizedBox(height: ArdiSpacing.gutterMd),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              source.name,
                              style: ArdiTypography.titleSm(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              source.subtitle,
                              style: ArdiTypography.bodySm(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: ArdiSpacing.gutterSm),
                      Text(
                        source.resolutionLabel,
                        style: ArdiTypography.monoSm(
                          color: isSelected
                              ? ArdiColors.primary
                              : ArdiColors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildCalibrationPanel(
    StudioViewModel vm,
    CaptureSource? active,
    DeviceLayerConfig dev,
  ) {
    return ArdiCard(
      padding: const EdgeInsets.all(ArdiSpacing.gutterXl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.only(bottom: ArdiSpacing.gutterMd),
            decoration: const BoxDecoration(
              border: Border(
                bottom: BorderSide(color: ArdiColors.outlineVariant, width: 1),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Device Layer Settings',
                        style: ArdiTypography.headlineMd(),
                      ),
                      Text(
                        active != null
                            ? '${active.name} · ${active.detailedMeta}'
                            : 'Belum ada sumber layar dipilih',
                        style: ArdiTypography.bodySm(),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: ArdiSpacing.gutterSm),
                Text(
                  active?.tag ?? 'NO SOURCE',
                  style: ArdiTypography.monoSm(color: ArdiColors.tertiary),
                ),
              ],
            ),
          ),
          const SizedBox(height: ArdiSpacing.gutterLg),
          ArdiDropdownField<CaptureRegion>(
            label: 'Capture Region',
            value: dev.captureRegion,
            items: CaptureRegion.values
                .map(
                  (r) => DropdownMenuItem<CaptureRegion>(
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
              if (val != null) vm.updateCaptureRegion(val);
            },
          ),
          const SizedBox(height: ArdiSpacing.gutterMd),
          ArdiDropdownField<CaptureResolutionPreset>(
            label: 'Output Resolution & Frame Rate',
            value: dev.resolutionPreset,
            items: CaptureResolutionPreset.values
                .map(
                  (p) => DropdownMenuItem<CaptureResolutionPreset>(
                    value: p,
                    child: Text(
                      p.dropdownLabel,
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                    ),
                  ),
                )
                .toList(),
            onChanged: (val) {
              if (val != null) vm.updateResolutionPreset(val);
            },
          ),
          const SizedBox(height: ArdiSpacing.gutterMd),
          ArdiSliderField(
            label: 'Frame Corner Radius',
            valueText: '${dev.cornerRadiusPx} px',
            value: dev.cornerRadiusPx.toDouble(),
            min: 0,
            max: 32,
            divisions: 8,
            onChanged: (v) => vm.updateCornerRadius(v.round()),
          ),
          const SizedBox(height: ArdiSpacing.gutterSm),
          ArdiSliderField(
            label: 'Stage Inset Padding',
            valueText: '${dev.stagePaddingPx} px',
            value: dev.stagePaddingPx.toDouble(),
            min: 0,
            max: 48,
            divisions: 6,
            highlightValue: false,
            onChanged: (v) => vm.updateStagePadding(v.round()),
          ),
          const SizedBox(height: ArdiSpacing.gutterMd),
          const Divider(color: ArdiColors.outlineVariant, height: 1),
          const SizedBox(height: ArdiSpacing.gutterMd),
          ArdiToggleTile(
            title: 'Highlight cursor clicks',
            value: dev.highlightCursorClicks,
            onChanged: vm.toggleHighlightCursor,
          ),
          const SizedBox(height: ArdiSpacing.gutterSm),
          ArdiToggleTile(
            title: 'Smooth cursor motion',
            value: dev.smoothCursorMotion,
            onChanged: vm.toggleSmoothCursor,
          ),
          const SizedBox(height: ArdiSpacing.gutterSm),
          ArdiToggleTile(
            title: 'Hide desktop notifications',
            value: dev.hideDesktopNotifications,
            onChanged: vm.toggleHideNotifications,
          ),
        ],
      ),
    );
  }
}

class _SourcePreviewThumbnail extends StatelessWidget {
  const _SourcePreviewThumbnail({
    required this.source,
    this.livePreviewBytes,
  });

  final CaptureSource source;
  final Uint8List? livePreviewBytes;

  @override
  Widget build(BuildContext context) {
    if (source.isPrimary) {
      return Container(
        padding: const EdgeInsets.all(ArdiSpacing.gutterSm),
        decoration: BoxDecoration(
          color: ArdiColors.surfaceContainerLowest,
          borderRadius: ArdiRadius.mdBorder,
          border: Border.all(color: ArdiColors.outlineVariant),
        ),
        child: Column(
          children: [
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: const BoxDecoration(
                  color: ArdiColors.surfaceContainerHighest,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(6)),
                  border: Border.fromBorderSide(
                    BorderSide(color: ArdiColors.outlineVariant),
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: livePreviewBytes != null
                      ? Image.memory(
                          livePreviewBytes!,
                          fit: BoxFit.cover,
                          width: double.infinity,
                          gaplessPlayback: true,
                        )
                      : Container(
                          color: ArdiColors.surfaceContainer,
                          alignment: Alignment.center,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.laptop_mac,
                                size: 32,
                                color: ArdiColors.primary,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'LIVE LAPTOP DISPLAY',
                                style: ArdiTypography.monoSm(),
                              ),
                            ],
                          ),
                        ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Container(
                height: 6,
                decoration: const BoxDecoration(
                  color: ArdiColors.surfaceContainerHigh,
                  borderRadius: BorderRadius.vertical(bottom: Radius.circular(4)),
                  border: Border(
                    left: BorderSide(color: ArdiColors.outlineVariant),
                    right: BorderSide(color: ArdiColors.outlineVariant),
                    bottom: BorderSide(color: ArdiColors.outlineVariant),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    final (IconData icon, Color color, String badge) = switch (source.category) {
      CaptureSourceCategory.display => (
          Icons.desktop_windows,
          ArdiColors.tertiary,
          'EXTERNAL DISPLAY',
        ),
      CaptureSourceCategory.window => (
          Icons.web_asset,
          ArdiColors.secondary,
          'SINGLE APPLICATION WINDOW',
        ),
    };

    return Container(
      decoration: BoxDecoration(
        color: ArdiColors.surfaceContainerLowest,
        borderRadius: ArdiRadius.mdBorder,
        border: Border.all(color: ArdiColors.outlineVariant),
      ),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(ArdiSpacing.gutterMd),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 36, color: color),
          const SizedBox(height: ArdiSpacing.gutterXs),
          Text(
            badge,
            style: ArdiTypography.monoSm(),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: ArdiMotion.stateChange,
          padding: const EdgeInsets.symmetric(
            horizontal: ArdiSpacing.gutterMd,
            vertical: 5,
          ),
          decoration: BoxDecoration(
            color: selected
                ? ArdiColors.primaryContainer
                : ArdiColors.surfaceContainerHigh,
            borderRadius: ArdiRadius.fullBorder,
            border: Border.all(
              color: selected ? ArdiColors.primary : ArdiColors.outlineVariant,
            ),
          ),
          child: Text(
            label,
            style: ArdiTypography.labelSm(
              color: selected
                  ? ArdiColors.onPrimaryContainer
                  : ArdiColors.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}
