import 'package:flutter/material.dart';
import 'package:numlab_frontend/core/theme/app_dimensions.dart';
import 'package:numlab_frontend/core/theme/app_elevation.dart';
import 'package:numlab_frontend/core/theme/app_motion.dart';
import 'package:numlab_frontend/core/theme/app_radii.dart';
import 'package:numlab_frontend/core/theme/app_spacing.dart';

/// Material handles focus, keyboard activation, pointer states and semantics.
abstract final class AppComponentThemes {
  static Color _overlay(Set<WidgetState> states, Color color) =>
      color.withValues(
        alpha: states.contains(WidgetState.focused)
            ? 0.16
            : states.contains(WidgetState.pressed)
            ? 0.12
            : states.contains(WidgetState.hovered)
            ? 0.08
            : 0,
      );

  static ButtonStyle _base(ColorScheme colors, TextTheme text) => ButtonStyle(
    // Finite width is essential inside Rows, dialogs and wrap layouts.
    minimumSize: const WidgetStatePropertyAll(
      Size(
        AppDimensions.touchTarget,
        AppDimensions.touchTarget,
      ),
    ),
    padding: const WidgetStatePropertyAll(AppSpacing.control),
    shape: const WidgetStatePropertyAll(
      RoundedRectangleBorder(
        borderRadius: AppRadii.control,
      ),
    ),
    textStyle: WidgetStatePropertyAll(text.labelLarge),
    elevation: const WidgetStatePropertyAll(AppElevation.flat),
    animationDuration: AppMotion.feedback,
    side: WidgetStateProperty.resolveWith(
      (states) => BorderSide(
        color: states.contains(WidgetState.focused)
            ? colors.onSurface
            : Colors.transparent,
        width: AppDimensions.focusBorder,
      ),
    ),
  );

  static ButtonStyle filled(ColorScheme colors, TextTheme text) =>
      _base(colors, text).copyWith(
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? colors.onSurface.withValues(alpha: 0.12)
              : colors.primary,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? colors.onSurface.withValues(alpha: 0.38)
              : colors.onPrimary,
        ),
        overlayColor: WidgetStateProperty.resolveWith(
          (states) => _overlay(states, colors.onPrimary),
        ),
      );

  static ButtonStyle text(ColorScheme colors, TextTheme text) =>
      _base(colors, text).copyWith(
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? colors.onSurface.withValues(alpha: 0.38)
              : colors.primary,
        ),
        overlayColor: WidgetStateProperty.resolveWith(
          (states) => _overlay(states, colors.primary),
        ),
      );

  static ButtonStyle outlined(ColorScheme colors, TextTheme text) =>
      AppComponentThemes.text(colors, text).copyWith(
        side: WidgetStateProperty.resolveWith(
          (states) => BorderSide(
            color: states.contains(WidgetState.disabled)
                ? colors.outlineVariant
                : states.contains(WidgetState.focused)
                ? colors.primary
                : colors.outline,
            width: states.contains(WidgetState.focused)
                ? AppDimensions.focusBorder
                : AppDimensions.border,
          ),
        ),
      );

  static ButtonStyle secondary(ColorScheme colors, TextTheme text) =>
      AppComponentThemes.text(colors, text).copyWith(
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? colors.onSurface.withValues(alpha: 0.12)
              : colors.primaryContainer,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? colors.onSurface.withValues(alpha: 0.38)
              : colors.onPrimaryContainer,
        ),
      );

  static ButtonStyle destructive(ColorScheme colors, TextTheme text) =>
      filled(colors, text).copyWith(
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? colors.onSurface.withValues(alpha: 0.12)
              : colors.error,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? colors.onSurface.withValues(alpha: 0.38)
              : colors.onError,
        ),
        overlayColor: WidgetStateProperty.resolveWith(
          (states) => _overlay(states, colors.onError),
        ),
      );

  static ButtonStyle destructiveOutlined(ColorScheme colors, TextTheme text) =>
      outlined(
        colors.copyWith(primary: colors.error, outline: colors.error),
        text,
      );

  static ButtonStyle icon(ColorScheme colors) => ButtonStyle(
    minimumSize: const WidgetStatePropertyAll(
      Size.square(AppDimensions.touchTarget),
    ),
    iconSize: const WidgetStatePropertyAll(AppDimensions.icon),
    foregroundColor: WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.disabled)
          ? colors.onSurface.withValues(alpha: 0.38)
          : states.contains(WidgetState.selected)
          ? colors.primary
          : colors.onSurfaceVariant,
    ),
    backgroundColor: WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.selected)
          ? colors.primaryContainer
          : Colors.transparent,
    ),
    overlayColor: WidgetStateProperty.resolveWith(
      (states) => _overlay(states, colors.primary),
    ),
    side: WidgetStateProperty.resolveWith(
      (states) => BorderSide(
        color: states.contains(WidgetState.focused)
            ? colors.primary
            : Colors.transparent,
        width: AppDimensions.focusBorder,
      ),
    ),
    animationDuration: AppMotion.feedback,
  );

  static InputDecorationTheme input(ColorScheme colors, TextTheme text) {
    OutlineInputBorder border(
      Color color, [
      double width = AppDimensions.border,
    ]) => OutlineInputBorder(
      borderRadius: AppRadii.control,
      borderSide: BorderSide(color: color, width: width),
    );
    return InputDecorationTheme(
      filled: true,
      fillColor: colors.surfaceContainer,
      contentPadding: AppSpacing.control,
      labelStyle: text.bodyMedium?.copyWith(color: colors.onSurfaceVariant),
      floatingLabelStyle: text.bodyMedium?.copyWith(color: colors.primary),
      hintStyle: text.bodyLarge?.copyWith(color: colors.onSurfaceVariant),
      helperStyle: text.bodyMedium?.copyWith(color: colors.onSurfaceVariant),
      errorStyle: text.bodyMedium?.copyWith(color: colors.error),
      errorMaxLines: 6,
      helperMaxLines: 6,
      border: border(colors.outline),
      enabledBorder: border(colors.outline),
      disabledBorder: border(colors.outlineVariant),
      focusedBorder: border(colors.primary, AppDimensions.focusBorder),
      errorBorder: border(colors.error),
      focusedErrorBorder: border(colors.error, AppDimensions.focusBorder),
      prefixIconColor: colors.onSurfaceVariant,
      suffixIconColor: colors.onSurfaceVariant,
      constraints: const BoxConstraints(minHeight: AppDimensions.touchTarget),
    );
  }

  static ChipThemeData chip(ColorScheme colors, TextTheme text) =>
      ChipThemeData(
        backgroundColor: colors.surfaceContainer,
        selectedColor: colors.primaryContainer,
        disabledColor: colors.onSurface.withValues(alpha: 0.12),
        labelStyle: text.labelMedium?.copyWith(color: colors.onSurface),
        checkmarkColor: colors.onPrimaryContainer,
        side: BorderSide(color: colors.outline),
        shape: const RoundedRectangleBorder(borderRadius: AppRadii.pill),
        padding: const EdgeInsets.all(AppSpacing.sm),
      );

  static TabBarThemeData tabs(ColorScheme colors, TextTheme text) =>
      TabBarThemeData(
        indicator: BoxDecoration(
          color: colors.primary,
          borderRadius: AppRadii.control,
        ),
        indicatorSize: TabBarIndicatorSize.tab,
        dividerColor: Colors.transparent,
        labelColor: colors.onPrimary,
        unselectedLabelColor: colors.onSurfaceVariant,
        labelStyle: text.labelMedium,
        unselectedLabelStyle: text.labelMedium,
        labelPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      );

  static ButtonStyle selection(ColorScheme colors, TextTheme text) =>
      _base(colors, text).copyWith(
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? colors.onSurface.withValues(alpha: 0.12)
              : states.contains(WidgetState.selected)
              ? colors.primary
              : colors.surfaceContainer,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? colors.onSurface.withValues(alpha: 0.38)
              : states.contains(WidgetState.selected)
              ? colors.onPrimary
              : colors.onSurfaceVariant,
        ),
        side: WidgetStatePropertyAll(BorderSide(color: colors.outline)),
        overlayColor: WidgetStateProperty.resolveWith(
          (states) => _overlay(
            states,
            states.contains(WidgetState.selected)
                ? colors.onPrimary
                : colors.primary,
          ),
        ),
      );

  static NavigationBarThemeData navigation(
    ColorScheme colors,
    TextTheme text,
  ) => NavigationBarThemeData(
    height: AppDimensions.navigation,
    elevation: AppElevation.flat,
    backgroundColor: colors.surface,
    surfaceTintColor: Colors.transparent,
    indicatorColor: colors.primaryContainer,
    labelTextStyle: WidgetStateProperty.resolveWith(
      (states) => text.labelSmall!.copyWith(
        color: states.contains(WidgetState.selected)
            ? colors.primary
            : colors.onSurfaceVariant,
      ),
    ),
    iconTheme: WidgetStateProperty.resolveWith(
      (states) => IconThemeData(
        color: states.contains(WidgetState.selected)
            ? colors.primary
            : colors.onSurfaceVariant,
        size: AppDimensions.icon,
      ),
    ),
  );
}
