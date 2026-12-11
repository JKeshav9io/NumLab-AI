import 'package:flutter/material.dart';
import 'package:numlab_frontend/core/theme/app_dimensions.dart';
import 'package:numlab_frontend/core/theme/app_spacing.dart';

class AppSection extends StatelessWidget {
  const AppSection({
    required this.title,
    required this.child,
    this.subtitle,
    this.trailing,
    super.key,
  });

  final String title;
  final String? subtitle;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final theme = Theme.of(context);
      final heading = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(title, style: theme.textTheme.titleMedium),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              subtitle!,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      );
      final stacked =
          !constraints.hasBoundedWidth ||
          constraints.maxWidth < AppDimensions.compactWidth ||
          MediaQuery.textScalerOf(context).scale(1) >
              AppDimensions.largeTextThreshold;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (trailing == null)
            heading
          else if (stacked) ...[
            heading,
            const SizedBox(height: AppSpacing.sm),
            trailing!,
          ] else
            Row(
              children: [
                Expanded(child: heading),
                const SizedBox(width: AppSpacing.md),
                trailing!,
              ],
            ),
          const SizedBox(height: AppSpacing.md),
          child,
        ],
      );
    },
  );
}
