import 'package:flutter/material.dart';

import '../../../../domain/models/studio_config.dart';
import '../../../core/theme/ardi_colors.dart';
import '../../../core/theme/ardi_tokens.dart';
import '../../../core/theme/ardi_typography.dart';
import '../../../core/widgets/ardi_components.dart';
import '../view_models/studio_view_model.dart';

/// Right-rail Island 1: Capture Layers selector (Camera Circle, Sound Integration, Device Layer).
class LayerStackPanel extends StatelessWidget {
  const LayerStackPanel({
    super.key,
    required this.viewModel,
  });

  final StudioViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final activeSource = viewModel.activeSource;
    final camName = viewModel.cameraConfig.deviceName.isNotEmpty
        ? viewModel.cameraConfig.deviceName
        : 'Belum ada kamera terdeteksi';
    final micName = viewModel.soundConfig.micDevice.isNotEmpty
        ? viewModel.soundConfig.micDevice
        : 'Belum ada mikrofon terdeteksi';
    final deviceLabel = activeSource != null
        ? '${activeSource.name} · ${activeSource.resolutionLabel}'
        : 'Belum ada layar terdeteksi';

    return ArdiCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Capture Layers', style: ArdiTypography.headlineMd()),
          const SizedBox(height: 2),
          Text(
            'Select a layer to calibrate its settings',
            style: ArdiTypography.bodySm(),
          ),
          const SizedBox(height: ArdiSpacing.gutterMd),
          _LayerRow(
            title: 'Camera Circle',
            subtitle: '$camName · Overlay',
            icon: Icons.videocam,
            iconBg: viewModel.selectedLayer == StudioLayerType.camera
                ? ArdiColors.primaryContainer
                : ArdiColors.surfaceContainerHighest,
            iconColor: viewModel.selectedLayer == StudioLayerType.camera
                ? ArdiColors.onPrimaryContainer
                : ArdiColors.primary,
            selected: viewModel.selectedLayer == StudioLayerType.camera,
            enabled: viewModel.cameraConfig.enabled,
            onSelect: () => viewModel.selectLayer(StudioLayerType.camera),
            onToggle: viewModel.toggleCameraEnabled,
          ),
          const SizedBox(height: ArdiSpacing.gutterSm),
          _LayerRow(
            title: 'Sound Integration',
            subtitle: '$micName + Desktop Audio',
            icon: Icons.graphic_eq,
            iconBg: ArdiColors.surfaceContainerHighest,
            iconColor: ArdiColors.success,
            selected: viewModel.selectedLayer == StudioLayerType.sound,
            enabled: viewModel.soundConfig.enabled,
            onSelect: () => viewModel.selectLayer(StudioLayerType.sound),
            onToggle: viewModel.toggleSoundEnabled,
          ),
          const SizedBox(height: ArdiSpacing.gutterSm),
          _LayerRow(
            title: 'Device Layer',
            subtitle: deviceLabel,
            icon: Icons.desktop_windows,
            iconBg: ArdiColors.surfaceContainerHighest,
            iconColor: ArdiColors.tertiary,
            selected: viewModel.selectedLayer == StudioLayerType.device,
            enabled: viewModel.deviceConfig.enabled,
            onSelect: () => viewModel.selectLayer(StudioLayerType.device),
            onToggle: viewModel.toggleDeviceEnabled,
          ),
        ],
      ),
    );
  }
}

class _LayerRow extends StatelessWidget {
  const _LayerRow({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.selected,
    required this.enabled,
    required this.onSelect,
    required this.onToggle,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final bool selected;
  final bool enabled;
  final VoidCallback onSelect;
  final ValueChanged<bool> onToggle;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onSelect,
        child: AnimatedContainer(
          duration: ArdiMotion.stateChange,
          curve: ArdiMotion.stateChangeCurve,
          padding: const EdgeInsets.all(ArdiSpacing.gutterMd),
          decoration: BoxDecoration(
            color: selected
                ? ArdiColors.surfaceContainerHigh
                : ArdiColors.surfaceContainerLow,
            borderRadius: ArdiRadius.lgBorder,
            border: Border.all(
              color: selected ? ArdiColors.primary : ArdiColors.outlineVariant,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: iconBg,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Icon(icon, size: 18, color: iconColor),
              ),
              const SizedBox(width: ArdiSpacing.gutterMd),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: ArdiTypography.titleSm(),
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      subtitle,
                      style: ArdiTypography.bodySm(),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: ArdiSpacing.gutterSm),
              ArdiToggleSwitch(
                value: enabled,
                onChanged: onToggle,
                semanticLabel: 'Enable $title layer',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
