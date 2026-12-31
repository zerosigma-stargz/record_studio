import 'package:flutter/material.dart';

import '../theme/ardi_colors.dart';
import '../theme/ardi_tokens.dart';
import '../theme/ardi_typography.dart';

/// Instrument panel island card communicating depth through tonal layers
/// and crisp 1px hairline outlines.
class ArdiCard extends StatelessWidget {
  const ArdiCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(ArdiSpacing.gutterLg),
    this.backgroundColor = ArdiColors.surfaceContainer,
    this.borderColor = ArdiColors.outlineVariant,
    this.borderWidth = 1,
    this.borderRadius,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color backgroundColor;
  final Color borderColor;
  final double borderWidth;
  final BorderRadius? borderRadius;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: ArdiMotion.stateChange,
      curve: ArdiMotion.stateChangeCurve,
      padding: padding,
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: borderRadius ?? ArdiRadius.lgBorder,
        border: Border.all(color: borderColor, width: borderWidth),
      ),
      child: child,
    );
  }
}

enum ArdiButtonVariant {
  primary,
  secondary,
  recording,
  warningOutline,
  primaryTinted,
  dangerOutline,
}

/// Full-pill tactile studio button matching DESIGN.md button variants.
class ArdiPillButton extends StatefulWidget {
  const ArdiPillButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.iconColor,
    this.variant = ArdiButtonVariant.secondary,
    this.compact = false,
    this.expand = false,
    this.enabled = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final Color? iconColor;
  final ArdiButtonVariant variant;
  final bool compact;
  final bool expand;
  final bool enabled;

  @override
  State<ArdiPillButton> createState() => _ArdiPillButtonState();
}

class _ArdiPillButtonState extends State<ArdiPillButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final isDisabled = !widget.enabled || widget.onPressed == null;

    Color bg;
    Color fg;
    Color? border;

    switch (widget.variant) {
      case ArdiButtonVariant.primary:
        bg = _hovered && !isDisabled ? ArdiColors.secondary : ArdiColors.primary;
        fg = ArdiColors.onPrimary;
        border = null;
      case ArdiButtonVariant.secondary:
        bg = _hovered && !isDisabled
            ? ArdiColors.surfaceContainerHighest
            : ArdiColors.surfaceContainerHigh;
        fg = ArdiColors.onSurface;
        border = ArdiColors.outlineVariant;
      case ArdiButtonVariant.recording:
        bg = _hovered && !isDisabled
            ? ArdiColors.recording.withValues(alpha: 0.9)
            : ArdiColors.recording;
        fg = ArdiColors.onRecording;
        border = null;
      case ArdiButtonVariant.warningOutline:
        bg = _hovered && !isDisabled
            ? ArdiColors.surfaceContainerHighest
            : ArdiColors.surfaceContainerHigh;
        fg = ArdiColors.warning;
        border = ArdiColors.warning;
      case ArdiButtonVariant.primaryTinted:
        bg = _hovered && !isDisabled
            ? ArdiColors.primaryContainer.withValues(alpha: 0.9)
            : ArdiColors.primaryContainer;
        fg = ArdiColors.onPrimaryContainer;
        border = ArdiColors.primary;
      case ArdiButtonVariant.dangerOutline:
        bg = _hovered && !isDisabled
            ? ArdiColors.surfaceContainerHighest
            : ArdiColors.surfaceContainerHigh;
        fg = ArdiColors.error;
        border = ArdiColors.outlineVariant;
    }

    final horizontalPad = widget.compact
        ? ArdiSpacing.gutterMd
        : (widget.variant == ArdiButtonVariant.primary ||
                widget.variant == ArdiButtonVariant.recording
            ? ArdiSpacing.gutterXl
            : ArdiSpacing.gutterLg);
    final verticalPad = widget.compact ? 6.0 : 9.0;

    return MouseRegion(
      cursor: isDisabled ? SystemMouseCursors.forbidden : SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: isDisabled ? null : widget.onPressed,
        child: Opacity(
          opacity: isDisabled ? 0.6 : 1.0,
          child: AnimatedContainer(
            duration: ArdiMotion.stateChange,
            curve: ArdiMotion.stateChangeCurve,
            width: widget.expand ? double.infinity : null,
            padding: EdgeInsets.symmetric(
              horizontal: horizontalPad,
              vertical: verticalPad,
            ),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: ArdiRadius.fullBorder,
              border: border != null ? Border.all(color: border, width: 1) : null,
            ),
            child: Row(
              mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (widget.icon != null) ...[
                  Icon(
                    widget.icon,
                    size: widget.compact ? 15 : 17,
                    color: widget.iconColor ?? fg,
                  ),
                  const SizedBox(width: 6),
                ],
                Flexible(
                  child: Text(
                    widget.label,
                    style: widget.compact
                        ? ArdiTypography.labelSm(color: fg)
                        : ArdiTypography.labelLg(color: fg),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Circular icon button (36×36px) matching Stitch `button-icon`.
class ArdiIconButton extends StatefulWidget {
  const ArdiIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.tooltip,
    this.iconColor = ArdiColors.onSurface,
    this.borderColor = ArdiColors.outlineVariant,
    this.size = 36,
  });

  final IconData icon;
  final VoidCallback onPressed;
  final String? tooltip;
  final Color iconColor;
  final Color borderColor;
  final double size;

  @override
  State<ArdiIconButton> createState() => _ArdiIconButtonState();
}

class _ArdiIconButtonState extends State<ArdiIconButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final button = MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onPressed,
        child: AnimatedContainer(
          duration: ArdiMotion.stateChange,
          curve: ArdiMotion.stateChangeCurve,
          width: widget.size,
          height: widget.size,
          decoration: BoxDecoration(
            color: _hovered
                ? ArdiColors.surfaceContainerHighest
                : ArdiColors.surfaceContainerHigh,
            shape: BoxShape.circle,
            border: Border.all(color: widget.borderColor, width: 1),
          ),
          alignment: Alignment.center,
          child: Icon(widget.icon, size: 18, color: widget.iconColor),
        ),
      ),
    );

    if (widget.tooltip != null) {
      return Tooltip(message: widget.tooltip!, child: button);
    }
    return button;
  }
}

/// Mechanical 44×24px pill toggle switch snapping in 100ms.
class ArdiToggleSwitch extends StatelessWidget {
  const ArdiToggleSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    this.semanticLabel,
  });

  final bool value;
  final ValueChanged<bool> onChanged;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      toggled: value,
      label: semanticLabel,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTap: () => onChanged(!value),
          child: AnimatedContainer(
            duration: ArdiMotion.stateChange,
            curve: ArdiMotion.stateChangeCurve,
            width: 44,
            height: 24,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: value
                  ? ArdiColors.primary
                  : ArdiColors.surfaceContainerHighest,
              borderRadius: ArdiRadius.fullBorder,
              border: value
                  ? null
                  : Border.all(color: ArdiColors.outlineVariant, width: 1),
            ),
            child: AnimatedAlign(
              duration: ArdiMotion.stateChange,
              curve: ArdiMotion.stateChangeCurve,
              alignment: value ? Alignment.centerRight : Alignment.centerLeft,
              child: Container(
                width: 16,
                height: 16,
                decoration: BoxDecoration(
                  color: value
                      ? ArdiColors.onPrimary
                      : ArdiColors.onSurfaceVariant,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Labelled toggle row matching `toggle-label` and `toggle-description`.
class ArdiToggleTile extends StatelessWidget {
  const ArdiToggleTile({
    super.key,
    required this.title,
    this.description,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String? description;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: ArdiRadius.baseBorder,
      onTap: () => onChanged(!value),
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: ArdiSpacing.gutterMd,
          vertical: description != null
              ? ArdiSpacing.gutterMd
              : ArdiSpacing.gutterSm,
        ),
        decoration: BoxDecoration(
          color: ArdiColors.surfaceContainerLow,
          borderRadius: ArdiRadius.baseBorder,
          border: Border.all(color: ArdiColors.outlineVariant, width: 1),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(title, style: ArdiTypography.bodyMd()),
                  if (description != null) ...[
                    const SizedBox(height: 2),
                    Text(description!, style: ArdiTypography.bodySm()),
                  ],
                ],
              ),
            ),
            const SizedBox(width: ArdiSpacing.gutterMd),
            ArdiToggleSwitch(
              value: value,
              onChanged: onChanged,
              semanticLabel: title,
            ),
          ],
        ),
      ),
    );
  }
}

/// Monospace tabular status pill badge matching `badge-status` / `badge-success`.
class ArdiStatusBadge extends StatelessWidget {
  const ArdiStatusBadge({
    super.key,
    required this.label,
    this.textColor = ArdiColors.onSurface,
    this.dotColor,
    this.backgroundColor = ArdiColors.surfaceContainerHighest,
    this.borderColor = ArdiColors.outlineVariant,
  });

  final String label;
  final Color textColor;
  final Color? dotColor;
  final Color backgroundColor;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: ArdiSpacing.gutterMd,
        vertical: 5,
      ),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: ArdiRadius.fullBorder,
        border: Border.all(color: borderColor, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dotColor != null) ...[
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: dotColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
          ],
          Text(
            label,
            style: ArdiTypography.monoSm(color: textColor),
          ),
        ],
      ),
    );
  }
}

/// Studio slider with right-aligned DM Mono tabular value readout.
class ArdiSliderField extends StatelessWidget {
  const ArdiSliderField({
    super.key,
    required this.label,
    required this.valueText,
    required this.value,
    required this.min,
    required this.max,
    this.divisions,
    required this.onChanged,
    this.highlightValue = true,
  });

  final String label;
  final String valueText;
  final double value;
  final double min;
  final double max;
  final int? divisions;
  final ValueChanged<double> onChanged;
  final bool highlightValue;

  @override
  Widget build(BuildContext context) {
    final safeValue = value.clamp(min, max);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(
                label,
                style: ArdiTypography.labelLg(),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: ArdiSpacing.gutterSm),
            Text(
              valueText,
              style: ArdiTypography.monoSm(
                color: highlightValue
                    ? ArdiColors.primary
                    : ArdiColors.onSurfaceVariant,
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        SliderTheme(
          data: Theme.of(context).sliderTheme.copyWith(
                trackShape: const RoundedRectSliderTrackShape(),
              ),
          child: Slider(
            value: safeValue,
            min: min,
            max: max,
            divisions: divisions,
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }
}

/// Dark recessed dropdown selector matching Stitch `select-native`.
class ArdiDropdownField<T> extends StatelessWidget {
  const ArdiDropdownField({
    super.key,
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
  });

  final String label;
  final T value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: ArdiTypography.labelSm()),
        const SizedBox(height: ArdiSpacing.gutterXs),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: ArdiSpacing.gutterMd),
          decoration: BoxDecoration(
            color: ArdiColors.surfaceContainerLow,
            borderRadius: ArdiRadius.baseBorder,
            border: Border.all(color: ArdiColors.outlineVariant, width: 1),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<T>(
              value: value,
              isExpanded: true,
              dropdownColor: ArdiColors.surfaceContainerHigh,
              iconEnabledColor: ArdiColors.onSurfaceVariant,
              style: ArdiTypography.bodyMd(),
              borderRadius: ArdiRadius.baseBorder,
              items: items,
              onChanged: onChanged,
            ),
          ),
        ),
      ],
    );
  }
}
