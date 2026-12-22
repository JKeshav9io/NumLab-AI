import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:numlab_frontend/core/router/app_router.dart';
import 'package:numlab_frontend/core/theme/theme.dart';
import 'package:numlab_frontend/features/solvers/domain/models/models.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/discovery/solver_category_icon.dart';
import 'package:numlab_frontend/shared/widgets/widgets.dart';

class SolverMethodCard extends StatelessWidget {
  const SolverMethodCard({required this.method, super.key});
  final SolverMethodConfig method;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      key: Key('discovery_method_${method.id}'),
      onTap: () =>
          context.go(AppRoutes.workspace(method.category.id, method.id)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SolverCategoryIcon(category: method.category),
          const AppGap(axis: Axis.horizontal),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(method.name, style: theme.textTheme.titleSmall),
                const AppGap(extent: AppSpacing.xs),
                Text(
                  method.description,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const ExcludeSemantics(
            child: Icon(Icons.chevron_right, size: AppDimensions.iconSmall),
          ),
        ],
      ),
    );
  }
}
