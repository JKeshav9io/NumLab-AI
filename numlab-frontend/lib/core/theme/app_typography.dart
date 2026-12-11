import 'package:flutter/material.dart';

/// App typography definitions following Material 3 scale.
abstract final class AppTypography {
  static const TextStyle displayLarge = TextStyle(
    fontSize: 32,
    fontWeight: FontWeight.bold,
    letterSpacing: -0.5,
  );

  static const TextStyle headlineMedium = TextStyle(
    fontSize: 24,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.2,
  );

  static const TextStyle titleMedium = TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.w600,
  );

  static const TextStyle bodyLarge = TextStyle(
    fontSize: 16,
    height: 1.5,
  );

  static const TextStyle bodyMedium = TextStyle(
    fontSize: 14,
    height: 1.4,
  );

  static const TextStyle labelSmall = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w500,
    letterSpacing: 0.2,
  );

  /// Monospaced style for mathematical expressions and iteration tables
  static const TextStyle codeMono = TextStyle(
    fontFamily: 'monospace',
    fontSize: 13,
    fontWeight: FontWeight.w500,
  );

  /// Technical input styling only; performs no parsing or typesetting.
  static const TextStyle inputMono = TextStyle(
    fontFamily: 'monospace',
    fontSize: 16,
    height: 1.5,
  );

  static TextTheme textTheme(Color foreground, Color secondary) =>
      TextTheme(
            displayLarge: displayLarge.copyWith(height: 1.2),
            displayMedium: displayLarge.copyWith(fontSize: 28, height: 1.2),
            displaySmall: headlineMedium.copyWith(fontSize: 26, height: 1.25),
            headlineLarge: headlineMedium.copyWith(fontSize: 26, height: 1.25),
            headlineMedium: headlineMedium.copyWith(height: 1.25),
            headlineSmall: headlineMedium.copyWith(fontSize: 22, height: 1.3),
            titleLarge: titleMedium.copyWith(fontSize: 20, height: 1.3),
            titleMedium: titleMedium.copyWith(height: 1.3),
            titleSmall: titleMedium.copyWith(fontSize: 16, height: 1.3),
            bodyLarge: bodyLarge,
            bodyMedium: bodyMedium.copyWith(height: 1.5),
            bodySmall: bodyMedium.copyWith(
              fontSize: 12,
              height: 1.5,
              color: secondary,
            ),
            labelLarge: titleMedium.copyWith(fontSize: 16, height: 1.3),
            labelMedium: labelSmall.copyWith(fontSize: 14, height: 1.4),
            labelSmall: labelSmall.copyWith(height: 1.4, color: secondary),
          )
          .apply(bodyColor: foreground, displayColor: foreground)
          .copyWith(
            bodySmall: bodyMedium.copyWith(
              fontSize: 12,
              height: 1.5,
              color: secondary,
            ),
            labelSmall: labelSmall.copyWith(height: 1.4, color: secondary),
          );
}
