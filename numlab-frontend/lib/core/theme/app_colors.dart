import 'package:flutter/material.dart';

/// Palette from the supplied light/dark mockups. Prefer ColorScheme and
/// AppSemanticColors in theme-aware widgets; existing names remain compatible.
abstract final class AppColors {
  // Brand Colors
  static const Color primary = Color(0xFF027676);
  static const Color primaryLight = Color(0xFF37FCFA);
  static const Color primaryDark = Color(0xFF005C61);

  static const Color accent = Color(0xFF06B6D4);
  static const Color secondary = Color(0xFF7352CF);

  // Semantic Status Colors (aligned with solver convergence & HTTP codes)
  // Existing explicit feature colors remain compatible until screen migration.
  static const Color success = Color(0xFF10B981);
  static const Color error = Color(0xFFEF4444);
  static const Color warning = Color(0xFFF59E0B);
  static const Color info = Color(0xFF3B82F6);
  static const Color lightSuccess = Color(0xFF006C66);
  static const Color lightError = Color(0xFFB42334);
  static const Color lightWarning = Color(0xFF8A4B00);
  static const Color lightInfo = Color(0xFF175CD3);

  // Dark Theme Neutral Surfaces
  static const Color darkBackground = Color(0xFF06131D);
  static const Color darkSurface = Color(0xFF0C1D2B);
  static const Color darkCard = Color(0xFF142333);
  static const Color darkBorder = Color(0xFF244258);
  static const Color darkOutline = Color(0xFF8197B3);
  static const Color darkTextPrimary = Color(0xFFF4F8FF);
  static const Color darkTextSecondary = Color(0xFFB2C5E0);

  // Light Theme Neutral Surfaces
  static const Color lightBackground = Color(0xFFFDFDFE);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightCard = Color(0xFFF2F6FC);
  static const Color lightBorder = Color(0xFFDCE4F2);
  static const Color lightOutline = Color(0xFF657591);
  static const Color lightTextPrimary = Color(0xFF0D142B);
  static const Color lightTextSecondary = Color(0xFF4C5D82);

  static const Color lightPrimaryContainer = Color(0xFFE1F8F5);
  static const Color darkPrimaryContainer = Color(0xFF073C43);
  static const Color darkError = Color(0xFFFF8D99);
  static const Color lightErrorContainer = Color(0xFFFFECEF);
  static const Color darkErrorContainer = Color(0xFF391B28);
  static const Color lightWarningContainer = Color(0xFFFFF2D9);
  static const Color darkWarning = Color(0xFFFFC76A);
  static const Color darkWarningContainer = Color(0xFF332919);
  static const Color lightInfoContainer = Color(0xFFEAF2FF);
  static const Color darkInfo = Color(0xFF82B7FF);
  static const Color darkInfoContainer = Color(0xFF142A46);
  static const Color darkSuccess = Color(0xFF44E6D2);
}
