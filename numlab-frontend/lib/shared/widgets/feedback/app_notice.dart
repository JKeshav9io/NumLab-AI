import 'package:flutter/material.dart';
import 'package:numlab_frontend/core/theme/app_radii.dart';
import 'package:numlab_frontend/core/theme/app_semantic_colors.dart';
import 'package:numlab_frontend/core/theme/app_spacing.dart';

class AppNotice extends StatelessWidget {
  const AppNotice({
    required this.status,
    required this.message,
    this.title,
    this.action,
    super.key,
  });

  final AppStatus status;
  final String message;
  final String? title;
  final Widget? action;

  static IconData iconFor(AppStatus status) => switch (status) {
    AppStatus.success => Icons.check_circle_outline,
    AppStatus.error => Icons.error_outline,
    AppStatus.warning => Icons.warning_amber_rounded,
    AppStatus.info => Icons.info_outline,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tone = AppSemanticColors.of(context).status(status);
    return Semantics(
      liveRegion: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: tone.background,
          borderRadius: AppRadii.control,
        ),
        child: Padding(
          padding: AppSpacing.card,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ExcludeSemantics(
                child: Icon(iconFor(status), color: tone.foreground),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (title != null) ...[
                      Text(
                        title!,
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: tone.foreground,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                    ],
                    Text(
                      message,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: tone.foreground,
                      ),
                    ),
                    if (action != null) ...[
                      const SizedBox(height: AppSpacing.sm),
                      action!,
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
