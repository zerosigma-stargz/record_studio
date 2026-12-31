import 'package:flutter/material.dart';

import '../../../../domain/models/capture_source.dart';
import '../../../core/theme/ardi_colors.dart';
import '../../../core/theme/ardi_tokens.dart';
import '../../../core/theme/ardi_typography.dart';
import '../../../core/widgets/ardi_components.dart';
import '../view_models/studio_view_model.dart';

/// Quick Sources Switcher Modal matching `#sources-modal` in RecordingStudio.html.
Future<void> showQuickSourcesModal({
  required BuildContext context,
  required StudioViewModel viewModel,
  required VoidCallback onOpenFullSettings,
}) {
  return showDialog<void>(
    context: context,
    barrierColor: ArdiColors.background.withValues(alpha: 0.8),
    builder: (dialogContext) => _QuickSourcesDialog(
      viewModel: viewModel,
      onOpenFullSettings: () {
        Navigator.of(dialogContext).pop();
        onOpenFullSettings();
      },
    ),
  );
}

class _QuickSourcesDialog extends StatefulWidget {
  const _QuickSourcesDialog({
    required this.viewModel,
    required this.onOpenFullSettings,
  });

  final StudioViewModel viewModel;
  final VoidCallback onOpenFullSettings;

  @override
  State<_QuickSourcesDialog> createState() => _QuickSourcesDialogState();
}

class _QuickSourcesDialogState extends State<_QuickSourcesDialog> {
  late String _pendingSourceId;

  @override
  void initState() {
    super.initState();
    _pendingSourceId = widget.viewModel.activeSource?.id ?? '';
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final sources = widget.viewModel.availableSources.take(6).toList();
        final selected = sources.isEmpty
            ? null
            : sources.firstWhere(
                (s) => s.id == _pendingSourceId,
                orElse: () => widget.viewModel.activeSource ?? sources.first,
              );

        return Dialog(
          backgroundColor: Colors.transparent,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: ArdiCard(
              padding: const EdgeInsets.all(ArdiSpacing.gutterXl),
              borderRadius: ArdiRadius.xlBorder,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: const BoxDecoration(
                                color: ArdiColors.surfaceContainerHighest,
                                shape: BoxShape.circle,
                              ),
                              alignment: Alignment.center,
                              child: const Icon(
                                Icons.cast_connected,
                                size: 20,
                                color: ArdiColors.secondary,
                              ),
                            ),
                            const SizedBox(width: ArdiSpacing.gutterMd),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Input & Capture Sources',
                                    style: ArdiTypography.headlineMd(),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  Text(
                                    'Ganti sumber layar atau jendela aplikasi secara cepat',
                                    style: ArdiTypography.bodySm(),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: ArdiSpacing.gutterSm),
                      ArdiIconButton(
                        icon: Icons.close,
                        tooltip: 'Tutup panel Sources',
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: ArdiSpacing.gutterMd),
                  const Divider(color: ArdiColors.outlineVariant, height: 1),
                  const SizedBox(height: ArdiSpacing.gutterLg),

                  // 2-column quick source cards from live laptop displays & windows
                  if (sources.isEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(ArdiSpacing.gutterLg),
                      decoration: BoxDecoration(
                        color: ArdiColors.surfaceContainerLow,
                        borderRadius: ArdiRadius.lgBorder,
                        border: Border.all(color: ArdiColors.outlineVariant),
                      ),
                      child: Text(
                        'Belum ada layar/jendela Windows terdeteksi. Klik "Scan Perangkat Asli" di bawah.',
                        style: ArdiTypography.bodySm(),
                      ),
                    )
                  else
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        crossAxisSpacing: ArdiSpacing.gutterSm,
                        mainAxisSpacing: ArdiSpacing.gutterSm,
                        mainAxisExtent: 74,
                      ),
                      itemCount: sources.length,
                      itemBuilder: (context, index) {
                        final source = sources[index];
                        final isSelected = source.id == selected?.id;
                      return MouseRegion(
                        cursor: SystemMouseCursors.click,
                        child: GestureDetector(
                          onTap: () => setState(() => _pendingSourceId = source.id),
                          child: AnimatedContainer(
                            duration: ArdiMotion.stateChange,
                            padding: const EdgeInsets.all(ArdiSpacing.gutterMd),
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
                            child: Row(
                              children: [
                                Icon(
                                  _iconForCategory(source.category),
                                  size: 20,
                                  color: _colorForCategory(source.category),
                                ),
                                const SizedBox(width: ArdiSpacing.gutterSm),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        source.name,
                                        style: ArdiTypography.titleSm(),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      Text(
                                        source.detailedMeta,
                                        style: ArdiTypography.monoSm(),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: ArdiSpacing.gutterMd),

                  // Hardware scan status bar
                  Container(
                    padding: const EdgeInsets.all(ArdiSpacing.gutterMd),
                    decoration: BoxDecoration(
                      color: ArdiColors.surfaceContainerLow,
                      borderRadius: ArdiRadius.baseBorder,
                      border: Border.all(color: ArdiColors.outlineVariant),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                'Kamera: ${widget.viewModel.cameraConfig.deviceName.isNotEmpty ? widget.viewModel.cameraConfig.deviceName : 'Tidak terdeteksi'} · Mic: ${widget.viewModel.soundConfig.micDevice.isNotEmpty ? widget.viewModel.soundConfig.micDevice : 'Tidak terdeteksi'}',
                                style: ArdiTypography.bodySm(),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              selected != null
                                  ? 'ACTIVE: ${selected.tag}'
                                  : 'NO SOURCE',
                              style: ArdiTypography.monoSm(
                                color: selected != null
                                    ? ArdiColors.success
                                    : ArdiColors.warning,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        const Divider(
                          color: ArdiColors.outlineVariant,
                          height: 1,
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                widget.viewModel.scanFeedback ??
                                    'Klik scan untuk membaca perangkat Windows secara langsung',
                                style: ArdiTypography.bodySm(),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 8),
                            ArdiPillButton(
                              label: widget.viewModel.isScanningDevices
                                  ? 'Memindai...'
                                  : 'Scan Perangkat Asli',
                              icon: Icons.sensors,
                              iconColor: ArdiColors.tertiary,
                              compact: true,
                              enabled: !widget.viewModel.isScanningDevices,
                              onPressed: () =>
                                  widget.viewModel.rescanDevices(startWebcam: true),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: ArdiSpacing.gutterLg),
                  const Divider(color: ArdiColors.outlineVariant, height: 1),
                  const SizedBox(height: ArdiSpacing.gutterMd),

                  SizedBox(
                    width: double.infinity,
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: ArdiSpacing.gutterSm,
                      runSpacing: ArdiSpacing.gutterSm,
                      children: [
                        ArdiPillButton(
                          label: 'Buka Pengaturan Lengkap',
                          icon: Icons.tune,
                          onPressed: widget.onOpenFullSettings,
                        ),
                        ArdiPillButton(
                          label: 'Terapkan Source',
                          variant: ArdiButtonVariant.primary,
                          enabled: selected != null,
                          onPressed: selected == null
                              ? null
                              : () {
                                  widget.viewModel.selectCaptureSource(selected.id);
                                  Navigator.of(context).pop();
                                },
                        ),
                      ],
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

  IconData _iconForCategory(CaptureSourceCategory category) => switch (category) {
        CaptureSourceCategory.display => Icons.laptop_mac,
        CaptureSourceCategory.window => Icons.web_asset,
      };

  Color _colorForCategory(CaptureSourceCategory category) => switch (category) {
        CaptureSourceCategory.display => ArdiColors.primary,
        CaptureSourceCategory.window => ArdiColors.secondary,
      };
}
