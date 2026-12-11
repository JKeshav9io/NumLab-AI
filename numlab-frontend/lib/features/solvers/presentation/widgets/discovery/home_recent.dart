import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:numlab_frontend/core/router/app_router.dart';
import 'package:numlab_frontend/core/theme/theme.dart';
import 'package:numlab_frontend/features/auth/presentation/bloc/bloc.dart';
import 'package:numlab_frontend/features/history/presentation/bloc/bloc.dart';
import 'package:numlab_frontend/features/history/presentation/widgets/history_run_metadata.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/discovery/solver_category_icon.dart';
import 'package:numlab_frontend/shared/widgets/widgets.dart';

/// Compact real history rows; no solver work or report requests occur here.
class HomeRecent extends StatelessWidget {
  const HomeRecent({super.key});

  @override
  Widget build(BuildContext context) => BlocBuilder<HistoryBloc, HistoryState>(
    builder: (context, state) {
      final bloc = context.read<HistoryBloc>();
      final runs = state.currentRuns;
      if (runs.isEmpty) {
        return const AppStatePanel(
          title: 'No recent calculations',
          message:
              'Your past calculations will appear here after you start solving problems.',
          icon: Icons.history,
        );
      }
      final theme = Theme.of(context);
      return Column(
        children: [
          for (final run in runs.take(5))
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xs),
              child: AppCard(
                key: Key('home_recent_${run.id}'),
                padding: AppSpacing.control,
                onTap: () async {
                  await context.push<void>(AppRoutes.historyDetail(run.id));
                  if (!bloc.isClosed) {
                    bloc.add(const HistoryRefreshRequested(force: true));
                  }
                },
                child: Row(
                  children: [
                    if (HistoryRunMetadata.configuration(run)?.category
                        case final category?) ...[
                      SolverCategoryIcon(category: category),
                      const AppGap(
                        axis: Axis.horizontal,
                        extent: AppSpacing.sm,
                      ),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            HistoryRunMetadata.configuration(
                                  run,
                                )?.category.displayName ??
                                'Calculation',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall,
                          ),
                          const AppGap(extent: AppSpacing.xs),
                          Text(
                            HistoryRunMetadata.configuration(run)?.name ??
                                HistoryRunMetadata.method(run),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    AppActionMenu(
                      key: Key('home_recent_menu_${run.id}'),
                      tooltip: 'Options for ${HistoryRunMetadata.method(run)}',
                      dismissOn: context.read<AuthBloc>().stream,
                      dismissOnChange: GoRouter.maybeOf(
                        context,
                      )?.routerDelegate,
                      sessionSnapshot: () => context.read<AuthBloc>().state,
                      actions: [
                        AppMenuAction(
                          key: const Key('home_recent_open'),
                          label: 'Open',
                          icon: Icons.open_in_new,
                          onPressed: () async {
                            await context.push<void>(
                              AppRoutes.historyDetail(run.id),
                            );
                            if (!bloc.isClosed) {
                              bloc.add(
                                const HistoryRefreshRequested(force: true),
                              );
                            }
                          },
                        ),
                        AppMenuAction(
                          key: const Key('home_recent_report'),
                          label: 'View Report',
                          icon: Icons.description_outlined,
                          onPressed: () async {
                            await context.push<void>(
                              AppRoutes.reportPreview(run.id),
                            );
                            if (!bloc.isClosed) {
                              bloc.add(
                                const HistoryRefreshRequested(force: true),
                              );
                            }
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
        ],
      );
    },
  );
}
