import 'package:flutter/material.dart';

import '../../../core/theme/ardi_colors.dart';
import '../../../core/theme/ardi_tokens.dart';
import '../../../core/theme/ardi_typography.dart';
import '../../../core/widgets/ardi_components.dart';
import '../view_models/studio_view_model.dart';

/// Recording Timestamps card: toggle on-screen timecode HUD & add/remove chapter markers.
class TimestampsCard extends StatelessWidget {
  const TimestampsCard({
    super.key,
    required this.viewModel,
  });

  final StudioViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final markers = viewModel.timestamps;

    return ArdiCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: ArdiSpacing.gutterMd,
            runSpacing: ArdiSpacing.gutterSm,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.schedule, size: 20, color: ArdiColors.primary),
                  const SizedBox(width: ArdiSpacing.gutterSm),
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Recording Timestamps', style: ArdiTypography.headlineMd()),
                        Text(
                          'Mark key moments or toggle on-screen timecode (Ctrl+M)',
                          style: ArdiTypography.bodySm(),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('On-screen timestamp', style: ArdiTypography.labelSm()),
                  const SizedBox(width: ArdiSpacing.gutterSm),
                  ArdiToggleSwitch(
                    value: viewModel.showTimestampHud,
                    onChanged: viewModel.toggleTimestampHud,
                    semanticLabel: 'Toggle on-screen timestamp',
                  ),
                  const SizedBox(width: ArdiSpacing.gutterMd),
                  ArdiPillButton(
                    label: 'Add Timestamp',
                    icon: Icons.bookmark_add,
                    variant: ArdiButtonVariant.primaryTinted,
                    compact: true,
                    onPressed: viewModel.addTimestampMarker,
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: ArdiSpacing.gutterMd),
          if (markers.isEmpty)
            Text(
              'No timestamps added yet. Click Add Timestamp to mark the current timecode.',
              style: ArdiTypography.bodySm(),
            )
          else
            Wrap(
              spacing: ArdiSpacing.gutterSm,
              runSpacing: ArdiSpacing.gutterSm,
              children: markers.map((marker) {
                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: ArdiSpacing.gutterMd,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: ArdiColors.surfaceContainerLow,
                    borderRadius: ArdiRadius.fullBorder,
                    border: Border.all(color: ArdiColors.outlineVariant),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        marker.formattedTimecode,
                        style: ArdiTypography.monoSm(color: ArdiColors.primary),
                      ),
                      const SizedBox(width: ArdiSpacing.gutterSm),
                      Text(
                        marker.label,
                        style: ArdiTypography.bodySm(color: ArdiColors.onSurface),
                      ),
                      const SizedBox(width: 6),
                      InkWell(
                        borderRadius: ArdiRadius.fullBorder,
                        onTap: () => viewModel.removeTimestampMarker(marker.id),
                        child: const Padding(
                          padding: EdgeInsets.all(2),
                          child: Icon(
                            Icons.close,
                            size: 14,
                            color: ArdiColors.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
        ],
      ),
    );
  }
}
