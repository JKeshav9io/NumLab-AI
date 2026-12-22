import 'package:flutter/widgets.dart';
import 'package:numlab_frontend/core/theme/app_radii.dart';

/// Standardized spacing and layout dimension constants.
/// Ensures consistent margins, paddings, and border radii across all widgets.
abstract final class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double compact = 12;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
  static const double xxl = 48;

  static const EdgeInsets page = EdgeInsets.all(md);
  static const EdgeInsets card = EdgeInsets.all(md);
  static const EdgeInsets control = EdgeInsets.symmetric(
    horizontal: md,
    vertical: compact,
  );

  // Border Radii
  static const double radiusSm = AppRadii.sm;
  static const double radiusMd = AppRadii.md;
  static const double radiusLg = AppRadii.lg;
  static const double radiusFull = AppRadii.full;
}
