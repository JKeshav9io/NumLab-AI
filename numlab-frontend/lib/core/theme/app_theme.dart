import 'package:flutter/material.dart';
import 'package:numlab_frontend/core/theme/app_colors.dart';
import 'package:numlab_frontend/core/theme/app_component_themes.dart';
import 'package:numlab_frontend/core/theme/app_dimensions.dart';
import 'package:numlab_frontend/core/theme/app_elevation.dart';
import 'package:numlab_frontend/core/theme/app_radii.dart';
import 'package:numlab_frontend/core/theme/app_semantic_colors.dart';
import 'package:numlab_frontend/core/theme/app_typography.dart';

/// Stable entry points used by the existing MaterialApp and feature tests.
abstract final class AppTheme {
  static final ThemeData lightTheme = _build(Brightness.light);
  static final ThemeData darkTheme = _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final colors = dark
        ? const ColorScheme.dark(
            primary: AppColors.primaryLight,
            onPrimary: AppColors.darkBackground,
            primaryContainer: AppColors.darkPrimaryContainer,
            onPrimaryContainer: AppColors.primaryLight,
            secondary: AppColors.darkInfo,
            onSecondary: AppColors.darkBackground,
            secondaryContainer: AppColors.darkInfoContainer,
            onSecondaryContainer: AppColors.darkInfo,
            tertiary: AppColors.secondary,
            onTertiary: AppColors.lightSurface,
            error: AppColors.darkError,
            onError: AppColors.darkBackground,
            errorContainer: AppColors.darkErrorContainer,
            onErrorContainer: AppColors.darkError,
            surface: AppColors.darkSurface,
            onSurface: AppColors.darkTextPrimary,
            onSurfaceVariant: AppColors.darkTextSecondary,
            surfaceContainerLowest: AppColors.darkBackground,
            surfaceContainerLow: AppColors.darkSurface,
            surfaceContainer: AppColors.darkCard,
            surfaceContainerHigh: AppColors.darkCard,
            surfaceContainerHighest: AppColors.darkCard,
            outline: AppColors.darkOutline,
            outlineVariant: AppColors.darkBorder,
            inverseSurface: AppColors.lightSurface,
            onInverseSurface: AppColors.lightTextPrimary,
            inversePrimary: AppColors.primary,
          )
        : const ColorScheme.light(
            primary: AppColors.primary,
            primaryContainer: AppColors.lightPrimaryContainer,
            onPrimaryContainer: AppColors.primaryDark,
            secondary: AppColors.lightInfo,
            onSecondary: AppColors.lightSurface,
            secondaryContainer: AppColors.lightInfoContainer,
            onSecondaryContainer: AppColors.lightInfo,
            tertiary: AppColors.secondary,
            error: AppColors.lightError,
            errorContainer: AppColors.lightErrorContainer,
            onErrorContainer: AppColors.lightError,
            onSurface: AppColors.lightTextPrimary,
            onSurfaceVariant: AppColors.lightTextSecondary,
            surfaceContainerLowest: AppColors.lightBackground,
            surfaceContainerLow: AppColors.lightSurface,
            surfaceContainer: AppColors.lightCard,
            surfaceContainerHigh: AppColors.lightCard,
            surfaceContainerHighest: AppColors.lightCard,
            outline: AppColors.lightOutline,
            outlineVariant: AppColors.lightBorder,
            inverseSurface: AppColors.darkSurface,
            onInverseSurface: AppColors.darkTextPrimary,
            inversePrimary: AppColors.primaryLight,
          );
    // Resolve SDK font defaults before sharing typography with component themes.
    // Otherwise explicit chip/segment styles can lose the inherited font family.
    final text = ThemeData(
      brightness: brightness,
      colorScheme: colors,
      textTheme: AppTypography.textTheme(
        colors.onSurface,
        colors.onSurfaceVariant,
      ),
    ).textTheme;
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colors,
      scaffoldBackgroundColor: colors.surfaceContainerLowest,
      textTheme: text,
      extensions: [
        if (dark) AppSemanticColors.dark else AppSemanticColors.light,
      ],
      visualDensity: VisualDensity.standard,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      shadowColor: AppElevation.shadow(brightness),
      splashFactory: NoSplash.splashFactory,
      iconTheme: IconThemeData(
        color: colors.onSurfaceVariant,
        size: AppDimensions.icon,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: colors.surfaceContainerLowest,
        foregroundColor: colors.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: AppElevation.flat,
        scrolledUnderElevation: AppElevation.flat,
        centerTitle: true,
        toolbarHeight: AppDimensions.toolbar,
        titleTextStyle: text.titleMedium,
      ),
      cardTheme: CardThemeData(
        color: colors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: AppElevation.flat,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadii.card,
          side: BorderSide(color: colors.outlineVariant),
        ),
      ),
      inputDecorationTheme: AppComponentThemes.input(colors, text),
      filledButtonTheme: FilledButtonThemeData(
        style: AppComponentThemes.filled(colors, text),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: AppComponentThemes.filled(colors, text),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: AppComponentThemes.outlined(colors, text),
      ),
      textButtonTheme: TextButtonThemeData(
        style: AppComponentThemes.text(colors, text),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: AppComponentThemes.icon(colors),
      ),
      chipTheme: AppComponentThemes.chip(colors, text),
      tabBarTheme: AppComponentThemes.tabs(colors, text),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: AppComponentThemes.selection(colors, text),
      ),
      navigationBarTheme: AppComponentThemes.navigation(colors, text),
      dividerTheme: DividerThemeData(
        color: colors.outlineVariant,
        thickness: AppDimensions.border,
        space: AppDimensions.border,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: AppElevation.overlay,
        shape: const RoundedRectangleBorder(borderRadius: AppRadii.card),
        titleTextStyle: text.titleLarge,
        contentTextStyle: text.bodyLarge,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: AppElevation.overlay,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(borderRadius: AppRadii.sheet),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: colors.primary),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? colors.onSurface.withValues(alpha: 0.38)
              : states.contains(WidgetState.selected)
              ? colors.onPrimary
              : colors.onSurfaceVariant,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? colors.onSurface.withValues(alpha: 0.12)
              : states.contains(WidgetState.selected)
              ? colors.primary
              : colors.surfaceContainer,
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? colors.onSurface.withValues(alpha: 0.12)
              : states.contains(WidgetState.error)
              ? colors.error
              : states.contains(WidgetState.selected)
              ? colors.primary
              : Colors.transparent,
        ),
        checkColor: WidgetStatePropertyAll(colors.onPrimary),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(
            Radius.circular(AppRadii.sm),
          ),
        ),
      ),
      tooltipTheme: TooltipThemeData(
        textStyle: text.bodyMedium?.copyWith(color: colors.onInverseSurface),
        decoration: BoxDecoration(
          color: colors.inverseSurface,
          borderRadius: AppRadii.control,
        ),
      ),
    );
  }
}
