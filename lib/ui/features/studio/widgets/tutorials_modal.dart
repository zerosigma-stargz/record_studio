import 'package:flutter/material.dart';

import '../../../core/theme/ardi_colors.dart';
import '../../../core/theme/ardi_tokens.dart';
import '../../../core/theme/ardi_typography.dart';
import '../../../core/widgets/ardi_components.dart';

/// Studio Tutorials Quick Guide modal matching `#tutorials-modal` in RecordingStudio.html.
Future<void> showTutorialsModal(BuildContext context) {
  return showDialog<void>(
    context: context,
    barrierColor: ArdiColors.background.withValues(alpha: 0.8),
    builder: (dialogContext) {
      return Dialog(
        backgroundColor: Colors.transparent,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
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
                              Icons.help,
                              size: 20,
                              color: ArdiColors.primary,
                            ),
                          ),
                          const SizedBox(width: ArdiSpacing.gutterMd),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Studio Tutorials',
                                  style: ArdiTypography.headlineMd(),
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text(
                                  'Quick walkthrough for Camera Circle, Sound Integration, and Device Layer',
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
                      tooltip: 'Close tutorials',
                      onPressed: () => Navigator.of(dialogContext).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: ArdiSpacing.gutterMd),
                const Divider(color: ArdiColors.outlineVariant, height: 1),
                const SizedBox(height: ArdiSpacing.gutterLg),
                const _GuideStepCard(
                  icon: Icons.videocam,
                  iconColor: ArdiColors.primary,
                  title: '1. Position Your Camera Circle',
                  body:
                      'Select Camera Circle in the right panel to resize diameter, adjust ring color & weight, mirror feed, snap to any corner, or drag freely inside the stage.',
                ),
                const SizedBox(height: ArdiSpacing.gutterSm),
                const _GuideStepCard(
                  icon: Icons.mic,
                  iconColor: ArdiColors.success,
                  title: '2. Balance Mic & System Audio',
                  body:
                      'Open Sound Integration to set mic gain, system audio mix, and auto-ducking, then verify both live meters in the top transport strip.',
                ),
                const SizedBox(height: ArdiSpacing.gutterSm),
                const _GuideStepCard(
                  icon: Icons.laptop_mac,
                  iconColor: ArdiColors.tertiary,
                  title: '3. Record, Trim & Render Smoothly',
                  body:
                      'Press Start Recording (or F9) and Pause/Resume (F10). After stopping, Ardi Studio automatically opens Preview & Export for quick trimming and fast MP4/WebM/MKV rendering.',
                ),
                const SizedBox(height: ArdiSpacing.gutterLg),
                const Divider(color: ArdiColors.outlineVariant, height: 1),
                const SizedBox(height: ArdiSpacing.gutterMd),
                Align(
                  alignment: Alignment.centerRight,
                  child: ArdiPillButton(
                    label: 'Got It, Back to Studio',
                    variant: ArdiButtonVariant.primary,
                    onPressed: () => Navigator.of(dialogContext).pop(),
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

class _GuideStepCard extends StatelessWidget {
  const _GuideStepCard({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(ArdiSpacing.gutterMd),
      decoration: BoxDecoration(
        color: ArdiColors.surfaceContainerLow,
        borderRadius: ArdiRadius.baseBorder,
        border: Border.all(color: ArdiColors.outlineVariant),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: const BoxDecoration(
              color: ArdiColors.surfaceContainerHighest,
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
                Text(title, style: ArdiTypography.titleSm()),
                const SizedBox(height: 2),
                Text(body, style: ArdiTypography.bodySm()),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
