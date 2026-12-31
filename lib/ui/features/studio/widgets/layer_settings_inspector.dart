import 'package:flutter/material.dart';

import '../../../../domain/models/studio_config.dart';
import '../../../core/theme/ardi_colors.dart';
import '../../../core/theme/ardi_tokens.dart';
import '../../../core/theme/ardi_typography.dart';
import '../../../core/widgets/ardi_components.dart';
import '../view_models/studio_view_model.dart';

/// Right-rail Island 2: Context-sensitive settings panel for Camera Circle,
/// Sound Integration, or Device Layer.
class LayerSettingsInspector extends StatelessWidget {
  const LayerSettingsInspector({
    super.key,
    required this.viewModel,
  });

  final StudioViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    return ArdiCard(
      child: AnimatedSwitcher(
        duration: ArdiMotion.surfaceEnter,
        switchInCurve: ArdiMotion.surfaceEnterCurve,
        switchOutCurve: ArdiMotion.surfaceExitCurve,
        child: switch (viewModel.selectedLayer) {
          StudioLayerType.camera => _CameraSettingsPanel(
              key: const ValueKey('panel-camera'),
              viewModel: viewModel,
            ),
          StudioLayerType.sound => _SoundSettingsPanel(
              key: const ValueKey('panel-sound'),
              viewModel: viewModel,
            ),
          StudioLayerType.device => _DeviceSettingsPanel(
              key: const ValueKey('panel-device'),
              viewModel: viewModel,
            ),
        },
      ),
    );
  }
}

class _CameraSettingsPanel extends StatelessWidget {
  const _CameraSettingsPanel({super.key, required this.viewModel});

  final StudioViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final cam = viewModel.cameraConfig;
    final devices = viewModel.cameraDevices.isEmpty
        ? const ['']
        : (viewModel.cameraDevices.contains(cam.deviceName)
            ? viewModel.cameraDevices
            : [cam.deviceName, ...viewModel.cameraDevices]);
    final selectedCam = devices.contains(cam.deviceName) ? cam.deviceName : devices.first;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _InspectorHeader(
          title: 'Camera Circle Settings',
          subtitle: 'Lens source, porthole diameter, and anchor',
          tag: 'CAM 01',
          tagColor: ArdiColors.primary,
        ),
        const SizedBox(height: ArdiSpacing.gutterLg),
        ArdiDropdownField<String>(
          label: 'Camera Source',
          value: selectedCam,
          items: devices
              .map(
                (d) => DropdownMenuItem<String>(
                  value: d,
                  child: Text(
                    d.isEmpty ? 'Tidak ada kamera terdeteksi' : d,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              )
              .toList(),
          onChanged: (val) {
            if (val != null && val.isNotEmpty) {
              viewModel.updateCameraDevice(val);
            }
          },
        ),
        const SizedBox(height: ArdiSpacing.gutterMd),
        ArdiSliderField(
          label: 'Circle Diameter',
          valueText: '${cam.diameterPx} px',
          value: cam.diameterPx.toDouble(),
          min: 100,
          max: 260,
          divisions: 40,
          onChanged: (v) => viewModel.updateCameraDiameter(v.round()),
        ),
        const SizedBox(height: ArdiSpacing.gutterSm),
        ArdiSliderField(
          label: 'Ring Border Weight',
          valueText: '${cam.ringWeightPx} px',
          value: cam.ringWeightPx.toDouble(),
          min: 0,
          max: 6,
          divisions: 6,
          highlightValue: false,
          onChanged: (v) => viewModel.updateRingWeight(v.round()),
        ),
        const SizedBox(height: ArdiSpacing.gutterSm),

        // Ring Color Swatch Picker
        Container(
          padding: const EdgeInsets.all(ArdiSpacing.gutterSm),
          decoration: BoxDecoration(
            color: ArdiColors.surfaceContainerLow,
            borderRadius: ArdiRadius.baseBorder,
            border: Border.all(color: ArdiColors.outlineVariant),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Ring Color',
                      style: ArdiTypography.labelSm(),
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      cam.ringSwatch.label,
                      style: ArdiTypography.monoSm(color: ArdiColors.primary),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: ArdiSpacing.gutterSm),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: RingSwatch.values.map((swatch) {
                  final active = cam.ringSwatch == swatch;
                  return Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: Tooltip(
                      message: swatch.label,
                      child: MouseRegion(
                        cursor: SystemMouseCursors.click,
                        child: GestureDetector(
                          onTap: () => viewModel.updateRingSwatch(swatch),
                          child: Container(
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                              color: Color(swatch.argb),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: active
                                    ? ArdiColors.onSurface
                                    : ArdiColors.outlineVariant,
                                width: active ? 2.5 : 1,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
        const SizedBox(height: ArdiSpacing.gutterMd),

        // Stage Anchor Position (TL / TR / BL / BR)
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Stage Anchor', style: ArdiTypography.labelSm()),
            Text(
              cam.anchor.badgeLabel,
              style: ArdiTypography.monoSm(color: ArdiColors.primary),
            ),
          ],
        ),
        const SizedBox(height: ArdiSpacing.gutterXs),
        Row(
          children: [
            CameraAnchor.tl,
            CameraAnchor.tr,
            CameraAnchor.bl,
            CameraAnchor.br,
          ].map((anchor) {
            final active = cam.anchor == anchor;
            return Expanded(
              child: Padding(
                padding: EdgeInsets.only(
                  right: anchor == CameraAnchor.br ? 0 : ArdiSpacing.gutterSm,
                ),
                child: MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    onTap: () => viewModel.snapCameraAnchor(anchor),
                    child: AnimatedContainer(
                      duration: ArdiMotion.stateChange,
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        color: active
                            ? ArdiColors.primaryContainer
                            : ArdiColors.surfaceContainerLow,
                        borderRadius: ArdiRadius.baseBorder,
                        border: Border.all(
                          color: active
                              ? ArdiColors.primary
                              : ArdiColors.outlineVariant,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        anchor.name.toUpperCase(),
                        style: ArdiTypography.monoSm(
                          color: active
                              ? ArdiColors.onPrimaryContainer
                              : ArdiColors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: ArdiSpacing.gutterMd),

        ArdiToggleTile(
          title: 'Mirror camera feed',
          value: cam.mirror,
          onChanged: viewModel.toggleCameraMirror,
        ),
        const SizedBox(height: ArdiSpacing.gutterSm),
        ArdiToggleTile(
          title: 'Soft background blur',
          value: cam.softBlur,
          onChanged: viewModel.toggleCameraSoftBlur,
        ),
      ],
    );
  }
}

class _SoundSettingsPanel extends StatelessWidget {
  const _SoundSettingsPanel({super.key, required this.viewModel});

  final StudioViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final sound = viewModel.soundConfig;
    final mics = viewModel.micDevices.isEmpty
        ? const ['']
        : (viewModel.micDevices.contains(sound.micDevice)
            ? viewModel.micDevices
            : [sound.micDevice, ...viewModel.micDevices]);
    final selectedMic = mics.contains(sound.micDevice) ? sound.micDevice : mics.first;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _InspectorHeader(
          title: 'Sound Integration',
          subtitle: 'Microphone bus, system audio, and ducking',
          tag: '44.1 KHZ',
          tagColor: ArdiColors.success,
        ),
        const SizedBox(height: ArdiSpacing.gutterLg),
        ArdiDropdownField<String>(
          label: 'Primary Microphone',
          value: selectedMic,
          items: mics
              .map(
                (m) => DropdownMenuItem<String>(
                  value: m,
                  child: Text(
                    m.isEmpty ? 'Tidak ada mikrofon terdeteksi' : m,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              )
              .toList(),
          onChanged: (val) {
            if (val != null && val.isNotEmpty) {
              viewModel.updateMicDevice(val);
            }
          },
        ),
        const SizedBox(height: ArdiSpacing.gutterMd),
        ArdiSliderField(
          label: 'Mic Input Gain',
          valueText: sound.gainLabel,
          value: sound.micGainDb.toDouble(),
          min: -24,
          max: 12,
          divisions: 36,
          onChanged: (v) => viewModel.updateMicGain(v.round()),
        ),
        const SizedBox(height: ArdiSpacing.gutterMd),
        ArdiDropdownField<SystemAudioMode>(
          label: 'System Audio Bus',
          value: sound.systemAudioMode,
          items: SystemAudioMode.values
              .map(
                (m) => DropdownMenuItem<SystemAudioMode>(
                  value: m,
                  child: Text(
                    m.label,
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                  ),
                ),
              )
              .toList(),
          onChanged: (val) {
            if (val != null) viewModel.updateSystemAudioMode(val);
          },
        ),
        const SizedBox(height: ArdiSpacing.gutterMd),
        ArdiSliderField(
          label: 'System Mix Level',
          valueText: '${sound.systemMixLevel}%',
          value: sound.systemMixLevel.toDouble(),
          min: 0,
          max: 100,
          divisions: 20,
          highlightValue: false,
          onChanged: (v) => viewModel.updateSystemMixLevel(v.round()),
        ),
        const SizedBox(height: ArdiSpacing.gutterMd),
        ArdiToggleTile(
          title: 'Auto-duck system audio',
          description: 'Lowers app volume by 8 dB while speaking.',
          value: sound.autoDuck,
          onChanged: viewModel.toggleAutoDuck,
        ),
      ],
    );
  }
}

class _DeviceSettingsPanel extends StatelessWidget {
  const _DeviceSettingsPanel({super.key, required this.viewModel});

  final StudioViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final dev = viewModel.deviceConfig;
    final sources = viewModel.availableSources;
    final active = viewModel.activeSource;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _InspectorHeader(
          title: 'Device Layer Settings',
          subtitle: 'Display source, frame rate, and cursor rules',
          tag: active?.tag ?? 'NO SOURCE',
          tagColor: ArdiColors.tertiary,
        ),
        const SizedBox(height: ArdiSpacing.gutterLg),
        ArdiDropdownField<String>(
          label: 'Capture Target',
          value: active?.id ?? '',
          items: sources.isEmpty
              ? const [
                  DropdownMenuItem<String>(
                    value: '',
                    child: Text('Belum ada layar terdeteksi'),
                  ),
                ]
              : sources
                  .map(
                    (s) => DropdownMenuItem<String>(
                      value: s.id,
                      child: Text(
                        '${s.name} (${s.resolutionLabel})',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  )
                  .toList(),
          onChanged: (val) {
            if (val != null && val.isNotEmpty) {
              viewModel.selectCaptureSource(val);
            }
          },
        ),
        const SizedBox(height: ArdiSpacing.gutterMd),
        ArdiDropdownField<CaptureResolutionPreset>(
          label: 'Resolution & Frame Rate',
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
            if (val != null) viewModel.updateResolutionPreset(val);
          },
        ),
        const SizedBox(height: ArdiSpacing.gutterMd),
        ArdiSliderField(
          label: 'Capture Corner Radius',
          valueText: '${dev.cornerRadiusPx} px',
          value: dev.cornerRadiusPx.toDouble(),
          min: 0,
          max: 32,
          divisions: 8,
          onChanged: (v) => viewModel.updateCornerRadius(v.round()),
        ),
        const SizedBox(height: ArdiSpacing.gutterMd),
        ArdiToggleTile(
          title: 'Auto-minimize saat mulai merekam',
          description: 'Mencegah jendela Ardi Studio ikut terekam (F9 Stop · F10 Pause).',
          value: dev.autoMinimizeOnRecord,
          onChanged: viewModel.toggleAutoMinimizeOnRecord,
        ),
        const SizedBox(height: ArdiSpacing.gutterSm),
        ArdiToggleTile(
          title: 'Highlight cursor clicks',
          value: dev.highlightCursorClicks,
          onChanged: viewModel.toggleHighlightCursor,
        ),
        const SizedBox(height: ArdiSpacing.gutterSm),
        ArdiToggleTile(
          title: 'Hide desktop notifications',
          value: dev.hideDesktopNotifications,
          onChanged: viewModel.toggleHideNotifications,
        ),
      ],
    );
  }
}

class _InspectorHeader extends StatelessWidget {
  const _InspectorHeader({
    required this.title,
    required this.subtitle,
    required this.tag,
    required this.tagColor,
  });

  final String title;
  final String subtitle;
  final String tag;
  final Color tagColor;

  @override
  Widget build(BuildContext context) {
    return Container(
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
                Text(title, style: ArdiTypography.headlineMd()),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: ArdiTypography.bodySm(),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: ArdiSpacing.gutterSm),
          Text(tag, style: ArdiTypography.monoSm(color: tagColor)),
        ],
      ),
    );
  }
}
