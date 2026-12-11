import 'package:flutter/material.dart';
import 'package:numlab_frontend/core/theme/app_dimensions.dart';
import 'package:numlab_frontend/core/theme/app_radii.dart';
import 'package:numlab_frontend/core/theme/app_semantic_colors.dart';
import 'package:numlab_frontend/core/theme/app_spacing.dart';

/// Noninteractive status label; meaning is carried by text, not color alone.
class AppBadge extends StatelessWidget {
  const AppBadge({required this.label, this.status, this.icon, super.key});

  final String label;
  final AppStatus? status;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tone = status == null
        ? null
        : AppSemanticColors.of(context).status(status!);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: tone?.background ?? theme.colorScheme.surfaceContainer,
        borderRadius: AppRadii.pill,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.xs,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                size: AppDimensions.iconSmall,
                color: tone?.foreground,
              ),
              const SizedBox(width: AppSpacing.xs),
            ],
            Flexible(
              child: Text(
                label,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: tone?.foreground ?? theme.colorScheme.onSurface,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
