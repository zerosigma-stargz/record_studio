import 'package:flutter/material.dart';

import 'ardi_colors.dart';
import 'ardi_tokens.dart';
import 'ardi_typography.dart';

abstract final class ArdiTheme {
  static ThemeData dark() {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: ArdiColors.primary,
      brightness: Brightness.dark,
      primary: ArdiColors.primary,
      onPrimary: ArdiColors.onPrimary,
      primaryContainer: ArdiColors.primaryContainer,
      onPrimaryContainer: ArdiColors.onPrimaryContainer,
      secondary: ArdiColors.secondary,
      onSecondary: ArdiColors.onSecondary,
      secondaryContainer: ArdiColors.secondaryContainer,
      onSecondaryContainer: ArdiColors.onSecondaryContainer,
      tertiary: ArdiColors.tertiary,
      onTertiary: ArdiColors.onTertiary,
      surface: ArdiColors.surface,
      onSurface: ArdiColors.onSurface,
      surfaceContainerLowest: ArdiColors.surfaceContainerLowest,
      surfaceContainerLow: ArdiColors.surfaceContainerLow,
      surfaceContainer: ArdiColors.surfaceContainer,
      surfaceContainerHigh: ArdiColors.surfaceContainerHigh,
      surfaceContainerHighest: ArdiColors.surfaceContainerHighest,
      onSurfaceVariant: ArdiColors.onSurfaceVariant,
      outline: ArdiColors.outline,
      outlineVariant: ArdiColors.outlineVariant,
      error: ArdiColors.error,
      onError: ArdiColors.onError,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: ArdiColors.background,
      canvasColor: ArdiColors.surfaceContainerLow,
      dividerColor: ArdiColors.outlineVariant,
      splashFactory: InkRipple.splashFactory,
      textSelectionTheme: const TextSelectionThemeData(
        cursorColor: ArdiColors.primary,
        selectionColor: ArdiColors.primaryContainer,
        selectionHandleColor: ArdiColors.primary,
      ),
      textTheme: TextTheme(
        displayMedium: ArdiTypography.displayMd(),
        headlineLarge: ArdiTypography.headlineLg(),
        headlineMedium: ArdiTypography.headlineMd(),
        titleSmall: ArdiTypography.titleSm(),
        bodyMedium: ArdiTypography.bodyMd(),
        bodySmall: ArdiTypography.bodySm(),
        labelLarge: ArdiTypography.labelLg(),
        labelSmall: ArdiTypography.labelSm(),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: ArdiColors.surfaceContainerLow,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: ArdiSpacing.gutterMd,
          vertical: 10,
        ),
        border: OutlineInputBorder(
          borderRadius: ArdiRadius.baseBorder,
          borderSide: const BorderSide(color: ArdiColors.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: ArdiRadius.baseBorder,
          borderSide: const BorderSide(color: ArdiColors.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: ArdiRadius.baseBorder,
          borderSide: const BorderSide(color: ArdiColors.primary, width: 1.5),
        ),
        hintStyle: ArdiTypography.bodySm(),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: ArdiColors.primary,
        inactiveTrackColor: ArdiColors.surfaceContainerHighest,
        thumbColor: ArdiColors.primary,
        overlayColor: ArdiColors.primary.withValues(alpha: 0.16),
        trackHeight: 5,
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
      ),
      scrollbarTheme: ScrollbarThemeData(
        thumbColor: WidgetStateProperty.all(ArdiColors.surfaceContainerHighest),
        radius: const Radius.circular(ArdiRadius.full),
        thickness: WidgetStateProperty.all(6),
      ),
    );
  }
}
