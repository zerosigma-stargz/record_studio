import 'package:flutter/material.dart';

/// Canonical Ardi Studio nocturnal broadcast control desk color palette
/// derived directly from DESIGN.md.
abstract final class ArdiColors {
  // Primary & Accent
  static const Color primary = Color(0xFFED7E37);
  static const Color onPrimary = Color(0xFF2B1000);
  static const Color primaryContainer = Color(0xFF592400);
  static const Color onPrimaryContainer = Color(0xFFFFDBCA);

  // Secondary & Tertiary
  static const Color secondary = Color(0xFFFAB894);
  static const Color onSecondary = Color(0xFF4E260C);
  static const Color secondaryContainer = Color(0xFF3E2D23);
  static const Color onSecondaryContainer = Color(0xFFF2DFD6);
  static const Color tertiary = Color(0xFF61D4FF);
  static const Color onTertiary = Color(0xFF003545);

  // Ambient Stage Radial Bloom
  static const Color bloom = Color(0xFF8C2400);

  // Stepped Nocturnal Surfaces
  static const Color background = Color(0xFF120D0B);
  static const Color onBackground = Color(0xFFF5ECE7);
  static const Color surface = Color(0xFF1B1411);
  static const Color onSurface = Color(0xFFF5ECE7);
  static const Color surfaceContainerLowest = Color(0xFF120D0B);
  static const Color surfaceContainerLow = Color(0xFF1F1714);
  static const Color surfaceContainer = Color(0xFF261D19);
  static const Color surfaceContainerHigh = Color(0xFF302520);
  static const Color surfaceContainerHighest = Color(0xFF3B2E28);
  static const Color onSurfaceVariant = Color(0xFFCBB8AE);

  // Crisp 1px Hairline Outlines
  static const Color outline = Color(0xFF8C786E);
  static const Color outlineVariant = Color(0xFF3D302A);

  // Functional Status & Telemetry
  static const Color recording = Color(0xFFDC2626);
  static const Color onRecording = Color(0xFFFFFFFF);
  static const Color success = Color(0xFF34D399);
  static const Color onSuccess = Color(0xFF052E1C);
  static const Color warning = Color(0xFFFBBF24);
  static const Color onWarning = Color(0xFF3B2500);
  static const Color error = Color(0xFFF87171);
  static const Color onError = Color(0xFF450A0A);
}
