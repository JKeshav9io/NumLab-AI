import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:numlab_frontend/core/router/app_router.dart';
import 'package:numlab_frontend/core/theme/theme.dart';
import 'package:numlab_frontend/features/history/domain/entities/history_run.dart';
import 'package:numlab_frontend/features/history/presentation/widgets/history_run_metadata.dart';
import 'package:numlab_frontend/features/solvers/domain/models/models.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/discovery/solver_category_icon.dart';
import 'package:numlab_frontend/shared/widgets/widgets.dart';

/// Natural-height saved-run card; the complete answer remains in Detail.
class HistoryListItem extends StatelessWidget {
  const HistoryListItem({required this.run, this.onTap, super.key});
  final HistoryRun run;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final showDecorations =
        MediaQuery.textScalerOf(context).scale(1) <=
        AppDimensions.largeTextThreshold;
    final category = HistoryRunMetadata.configuration(run)?.category;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: AppCard(
        key: Key('history_item_${run.id}'),
        onTap:
            onTap ??
            (GoRouter.maybeOf(context) == null
                ? null
                : () => context.go(AppRoutes.historyDetail(run.id))),
        child: Row(
          children: [
            if (showDecorations) ...[
              if (category != null)
                SolverCategoryIcon(category: category, distinctTint: true)
              else
                const Icon(Icons.calculate_outlined),
              const AppGap(axis: Axis.horizontal),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    switch (category) {
                      SolverCategory.ode => 'Solve ODE',
                      SolverCategory.linearAlgebra => 'Solve Ax = b',
                      _ => category?.displayName ?? run.method,
                    },
                    key: Key('history_item_method_${run.id}'),
                    style: theme.textTheme.titleMedium,
                  ),
                  if (category != null) ...[
                    const AppGap(extent: AppSpacing.xs),
                    Text(
                      HistoryRunMetadata.method(run),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                  const AppGap(extent: AppSpacing.sm),
                  Text(
                    HistoryRunMetadata.date(run.createdAt),
                    key: Key('history_item_date_${run.id}'),
                    style: theme.textTheme.bodySmall,
                  ),
                  if ((run.summaryPayload['status'] ??
                          run.outputPayload['status']) !=
                      'converged') ...[
                    const AppGap(extent: AppSpacing.xs),
                    AppBadge(
                      key: Key('history_item_status_${run.id}'),
                      label: HistoryRunMetadata.status(run),
                      status: HistoryRunMetadata.tone(run),
                    ),
                  ],
                ],
              ),
            ),
            if (showDecorations)
              const ExcludeSemantics(child: Icon(Icons.chevron_right)),
          ],
        ),
      ),
    );
  }
}
