import 'package:flutter/material.dart';

/// Strict 4px base grid spacing tokens from DESIGN.md.
abstract final class ArdiSpacing {
  static const double gutterXs = 4;
  static const double gutterSm = 8;
  static const double gutterMd = 12;
  static const double gutterLg = 16;
  static const double gutterXl = 24;
  static const double section = 32;
  static const double pageMargin = 20;
}

/// Concentric hardware island and pill geometry tokens from DESIGN.md.
abstract final class ArdiRadius {
  static const double sm = 8;
  static const double base = 12;
  static const double md = 16;
  static const double lg = 20;
  static const double xl = 24;
  static const double full = 9999;

  static final BorderRadius smBorder = BorderRadius.circular(sm);
  static final BorderRadius baseBorder = BorderRadius.circular(base);
  static final BorderRadius mdBorder = BorderRadius.circular(md);
  static final BorderRadius lgBorder = BorderRadius.circular(lg);
  static final BorderRadius xlBorder = BorderRadius.circular(xl);
  static final BorderRadius fullBorder = BorderRadius.circular(full);
}

/// Mechanical studio switch motion tokens from DESIGN.md.
abstract final class ArdiMotion {
  static const Duration stateChange = Duration(milliseconds: 100);
  static const Duration surfaceEnter = Duration(milliseconds: 200);
  static const Duration surfaceExit = Duration(milliseconds: 150);

  static const Curve stateChangeCurve = Curves.easeOut;
  static const Curve surfaceEnterCurve = Cubic(0.2, 0.0, 0.0, 1.0);
  static const Curve surfaceExitCurve = Cubic(0.3, 0.0, 1.0, 1.0);
}
