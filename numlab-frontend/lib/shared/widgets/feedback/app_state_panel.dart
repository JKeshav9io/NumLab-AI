import 'package:flutter/material.dart';
import 'package:numlab_frontend/core/theme/app_dimensions.dart';
import 'package:numlab_frontend/core/theme/app_semantic_colors.dart';
import 'package:numlab_frontend/core/theme/app_spacing.dart';
import 'package:numlab_frontend/shared/widgets/feedback/app_notice.dart';

/// Embeddable content; the hosting page supplies scrolling and recovery actions.
class AppStatePanel extends StatelessWidget {
  const AppStatePanel({
    required this.title,
    required this.message,
    this.status,
    this.icon,
    this.action,
    super.key,
  });

  final String title;
  final String message;
  final AppStatus? status;
  final IconData? icon;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = status == null
        ? theme.colorScheme.primary
        : AppSemanticColors.of(context).status(status!).foreground;
    return Semantics(
      liveRegion: status != null,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppDimensions.dialogWidth),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ExcludeSemantics(
                child: Icon(
                  icon ??
                      (status == null
                          ? Icons.search
                          : AppNotice.iconFor(status!)),
                  size: AppDimensions.illustration,
                  color: color,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Semantics(
                header: true,
                child: Text(
                  title,
                  style: theme.textTheme.titleMedium,
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                message,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              if (action != null) ...[
                const SizedBox(height: AppSpacing.lg),
                action!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}
