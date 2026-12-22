import 'package:flutter/material.dart';
import 'package:numlab_frontend/core/theme/theme.dart';
import 'package:numlab_frontend/features/solvers/domain/models/models.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/discovery/solver_category_icon.dart';
import 'package:numlab_frontend/shared/widgets/widgets.dart';

class SolverMethodHeader extends StatelessWidget {
  const SolverMethodHeader({required this.config, super.key});
  final SolverMethodConfig config;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final largeText =
        MediaQuery.textScalerOf(context).scale(1) >
        AppDimensions.largeTextThreshold;
    final details = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          config.category.displayName,
          style:
              (largeText
                      ? theme.textTheme.labelSmall
                      : theme.textTheme.labelMedium)
                  ?.copyWith(
                    color: theme.colorScheme.primary,
                  ),
        ),
        const AppGap(extent: AppSpacing.xs),
        Semantics(
          header: true,
          child: Text(
            largeText ? config.name : 'Active Method: ${config.name}',
            key: const Key('active_method_name_display'),
            style: largeText
                ? theme.textTheme.titleSmall
                : theme.textTheme.titleLarge,
          ),
        ),
        const AppGap(extent: AppSpacing.sm),
        Text(
          config.description,
          key: const Key('solver_description'),
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
    return AppCard(
      child: largeText
          ? details
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SolverCategoryIcon(category: config.category),
                const AppGap(axis: Axis.horizontal),
                Expanded(child: details),
              ],
            ),
    );
  }
}
