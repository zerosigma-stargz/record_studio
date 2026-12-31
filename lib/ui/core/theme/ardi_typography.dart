import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'ardi_colors.dart';

/// Three-family typography scale defined in DESIGN.md:
/// - Bricolage Grotesque: display & section headlines
/// - Hanken Grotesk: UI labels, body, titles
/// - DM Mono: tabular telemetry, timecodes, HUD badges
abstract final class ArdiTypography {
  /// Set to `true` in headless widget tests to avoid network/asset font errors.
  static bool useSystemFallbackFonts = false;

  static const List<FontFeature> _tabular = <FontFeature>[
    FontFeature.tabularFigures(),
  ];

  static TextStyle _display({
    required double fontSize,
    required FontWeight fontWeight,
    required double height,
    required double letterSpacing,
    required Color color,
    List<FontFeature>? fontFeatures,
  }) {
    if (useSystemFallbackFonts) {
      return TextStyle(
        fontSize: fontSize,
        fontWeight: fontWeight,
        height: height,
        letterSpacing: letterSpacing,
        color: color,
        fontFeatures: fontFeatures,
      );
    }
    return GoogleFonts.bricolageGrotesque(
      fontSize: fontSize,
      fontWeight: fontWeight,
      height: height,
      letterSpacing: letterSpacing,
      color: color,
      fontFeatures: fontFeatures,
    );
  }

  static TextStyle _body({
    required double fontSize,
    required FontWeight fontWeight,
    required double height,
    required double letterSpacing,
    required Color color,
  }) {
    if (useSystemFallbackFonts) {
      return TextStyle(
        fontSize: fontSize,
        fontWeight: fontWeight,
        height: height,
        letterSpacing: letterSpacing,
        color: color,
      );
    }
    return GoogleFonts.hankenGrotesk(
      fontSize: fontSize,
      fontWeight: fontWeight,
      height: height,
      letterSpacing: letterSpacing,
      color: color,
    );
  }

  static TextStyle _mono({
    required double fontSize,
    required FontWeight fontWeight,
    required double height,
    required double letterSpacing,
    required Color color,
  }) {
    if (useSystemFallbackFonts) {
      return TextStyle(
        fontFamily: 'monospace',
        fontSize: fontSize,
        fontWeight: fontWeight,
        height: height,
        letterSpacing: letterSpacing,
        color: color,
        fontFeatures: _tabular,
      );
    }
    return GoogleFonts.dmMono(
      fontSize: fontSize,
      fontWeight: fontWeight,
      height: height,
      letterSpacing: letterSpacing,
      color: color,
      fontFeatures: _tabular,
    );
  }

  static TextStyle displayMd({Color color = ArdiColors.onSurface}) => _display(
        fontSize: 36,
        fontWeight: FontWeight.w700,
        height: 42 / 36,
        letterSpacing: -0.5,
        color: color,
        fontFeatures: _tabular,
      );

  static TextStyle headlineLg({Color color = ArdiColors.onSurface}) => _display(
        fontSize: 24,
        fontWeight: FontWeight.w700,
        height: 30 / 24,
        letterSpacing: -0.25,
        color: color,
      );

  static TextStyle headlineMd({Color color = ArdiColors.onSurface}) => _display(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        height: 24 / 18,
        letterSpacing: 0,
        color: color,
      );

  static TextStyle titleSm({Color color = ArdiColors.onSurface}) => _body(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        height: 20 / 15,
        letterSpacing: 0,
        color: color,
      );

  static TextStyle bodyMd({Color color = ArdiColors.onSurface}) => _body(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        height: 20 / 14,
        letterSpacing: 0,
        color: color,
      );

  static TextStyle bodySm({Color color = ArdiColors.onSurfaceVariant}) => _body(
        fontSize: 12,
        fontWeight: FontWeight.w400,
        height: 16 / 12,
        letterSpacing: 0,
        color: color,
      );

  static TextStyle labelLg({Color color = ArdiColors.onSurface}) => _body(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        height: 18 / 13,
        letterSpacing: 0.1,
        color: color,
      );

  static TextStyle labelSm({Color color = ArdiColors.onSurfaceVariant}) => _body(
        fontSize: 12,
        fontWeight: FontWeight.w500,
        height: 14 / 12,
        letterSpacing: 0.2,
        color: color,
      );

  static TextStyle monoLg({Color color = ArdiColors.onSurface}) => _mono(
        fontSize: 18,
        fontWeight: FontWeight.w500,
        height: 22 / 18,
        letterSpacing: 0.5,
        color: color,
      );

  static TextStyle monoSm({Color color = ArdiColors.onSurfaceVariant}) => _mono(
        fontSize: 12,
        fontWeight: FontWeight.w500,
        height: 14 / 12,
        letterSpacing: 0.8,
        color: color,
      );
}
