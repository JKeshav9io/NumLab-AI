import 'package:flutter/material.dart';
import 'package:numlab_frontend/core/theme/app_component_themes.dart';
import 'package:numlab_frontend/core/theme/app_dimensions.dart';
import 'package:numlab_frontend/core/theme/app_motion.dart';
import 'package:numlab_frontend/core/theme/app_spacing.dart';
import 'package:numlab_frontend/shared/widgets/feedback/app_loading_indicator.dart';

enum AppButtonVariant {
  primary,
  secondary,
  outlined,
  text,
  destructive,
  destructiveOutlined,
}

/// Presentational only: callers supply busy/disabled state and dispatch events.
class AppButton extends StatelessWidget {
  const AppButton({
    required this.label,
    required this.onPressed,
    this.variant = AppButtonVariant.primary,
    this.icon,
    this.isLoading = false,
    this.loadingLabel = 'Loading',
    this.fullWidth = false,
    this.focusNode,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;
  final IconData? icon;
  final bool isLoading;
  final String loadingLabel;
  final bool fullWidth;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final style =
        switch (variant) {
          AppButtonVariant.primary => AppComponentThemes.filled(
            colors,
            theme.textTheme,
          ),
          AppButtonVariant.secondary => AppComponentThemes.secondary(
            colors,
            theme.textTheme,
          ),
          AppButtonVariant.outlined => AppComponentThemes.outlined(
            colors,
            theme.textTheme,
          ),
          AppButtonVariant.text => AppComponentThemes.text(
            colors,
            theme.textTheme,
          ),
          AppButtonVariant.destructive => AppComponentThemes.destructive(
            colors,
            theme.textTheme,
          ),
          AppButtonVariant.destructiveOutlined =>
            AppComponentThemes.destructiveOutlined(colors, theme.textTheme),
        }.copyWith(
          animationDuration: AppMotion.duration(context, AppMotion.feedback),
        );
    final content = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (isLoading) ...[
          ExcludeSemantics(
            child: AppLoadingIndicator(
              size: AppDimensions.iconSmall,
              color: colors.onSurface.withValues(alpha: 0.38),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
        ] else if (icon != null) ...[
          Icon(icon, size: AppDimensions.iconSmall),
          const SizedBox(width: AppSpacing.sm),
        ],
        Flexible(child: Text(label, textAlign: TextAlign.center)),
      ],
    );
    final callback = isLoading ? null : onPressed;
    final button = switch (variant) {
      AppButtonVariant.outlined ||
      AppButtonVariant.destructiveOutlined => OutlinedButton(
        style: style,
        onPressed: callback,
        focusNode: focusNode,
        child: content,
      ),
      AppButtonVariant.text => TextButton(
        style: style,
        onPressed: callback,
        focusNode: focusNode,
        child: content,
      ),
      _ => FilledButton(
        style: style,
        onPressed: callback,
        focusNode: focusNode,
        child: content,
      ),
    };
    return Semantics(
      liveRegion: isLoading,
      value: isLoading ? loadingLabel : null,
      child: fullWidth
          ? SizedBox(width: double.infinity, child: button)
          : button,
    );
  }
}
