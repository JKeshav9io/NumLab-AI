import 'package:flutter/material.dart';
import 'package:numlab_frontend/core/theme/app_colors.dart';

enum AppStatus { success, error, warning, info }

@immutable
class AppStatusColors {
  const AppStatusColors(this.foreground, this.background);

  final Color foreground;
  final Color background;

  AppStatusColors lerp(AppStatusColors other, double t) => AppStatusColors(
    Color.lerp(foreground, other.foreground, t)!,
    Color.lerp(background, other.background, t)!,
  );
}

@immutable
class AppSemanticColors extends ThemeExtension<AppSemanticColors> {
  const AppSemanticColors({
    required this.success,
    required this.error,
    required this.warning,
    required this.info,
  });

  static const light = AppSemanticColors(
    success: AppStatusColors(
      AppColors.lightSuccess,
      AppColors.lightPrimaryContainer,
    ),
    error: AppStatusColors(AppColors.lightError, AppColors.lightErrorContainer),
    warning: AppStatusColors(
      AppColors.lightWarning,
      AppColors.lightWarningContainer,
    ),
    info: AppStatusColors(AppColors.lightInfo, AppColors.lightInfoContainer),
  );
  static const dark = AppSemanticColors(
    success: AppStatusColors(
      AppColors.darkSuccess,
      AppColors.darkPrimaryContainer,
    ),
    error: AppStatusColors(AppColors.darkError, AppColors.darkErrorContainer),
    warning: AppStatusColors(
      AppColors.darkWarning,
      AppColors.darkWarningContainer,
    ),
    info: AppStatusColors(AppColors.darkInfo, AppColors.darkInfoContainer),
  );

  final AppStatusColors success;
  final AppStatusColors error;
  final AppStatusColors warning;
  final AppStatusColors info;

  static AppSemanticColors of(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<AppSemanticColors>() ??
        (theme.brightness == Brightness.dark ? dark : light);
  }

  AppStatusColors status(AppStatus status) => switch (status) {
    AppStatus.success => success,
    AppStatus.error => error,
    AppStatus.warning => warning,
    AppStatus.info => info,
  };

  @override
  AppSemanticColors copyWith({
    AppStatusColors? success,
    AppStatusColors? error,
    AppStatusColors? warning,
    AppStatusColors? info,
  }) => AppSemanticColors(
    success: success ?? this.success,
    error: error ?? this.error,
    warning: warning ?? this.warning,
    info: info ?? this.info,
  );

  @override
  AppSemanticColors lerp(AppSemanticColors? other, double t) => other == null
      ? this
      : AppSemanticColors(
          success: success.lerp(other.success, t),
          error: error.lerp(other.error, t),
          warning: warning.lerp(other.warning, t),
          info: info.lerp(other.info, t),
        );
}
