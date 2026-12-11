import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:numlab_frontend/core/router/app_router.dart';
import 'package:numlab_frontend/core/theme/app_semantic_colors.dart';
import 'package:numlab_frontend/core/theme/app_spacing.dart';
import 'package:numlab_frontend/features/history/presentation/bloc/bloc.dart';
import 'package:numlab_frontend/features/history/presentation/widgets/history_empty_state.dart';
import 'package:numlab_frontend/features/history/presentation/widgets/history_list.dart';
import 'package:numlab_frontend/features/history/presentation/widgets/history_refresh.dart';
import 'package:numlab_frontend/injection_container.dart';
import 'package:numlab_frontend/shared/widgets/widgets.dart';

/// Saved calculations with route-owned loading, refresh and pagination.
class HistoryPage extends StatelessWidget {
  const HistoryPage({
    this.bloc,
    this.onRunTap,
    this.routeObserver,
    super.key,
  });

  /// Optional pre-configured BLoC instance (e.g. for testing).
  final HistoryBloc? bloc;

  /// Optional item tap handler override (e.g. for testing).
  final void Function(String runId)? onRunTap;
  final RouteObserver<ModalRoute<dynamic>>? routeObserver;

  @override
  Widget build(BuildContext context) {
    if (bloc != null) {
      return BlocProvider<HistoryBloc>.value(
        value: bloc!,
        child: _HistoryPageView(
          onRunTap: onRunTap,
          routeObserver: routeObserver,
        ),
      );
    }

    return BlocProvider<HistoryBloc>(
      create: (_) => sl<HistoryBloc>(),
      child: _HistoryPageView(
        onRunTap: onRunTap,
        routeObserver: routeObserver,
      ),
    );
  }
}

class _HistoryPageView extends StatefulWidget {
  const _HistoryPageView({this.onRunTap, this.routeObserver});

  final void Function(String runId)? onRunTap;
  final RouteObserver<ModalRoute<dynamic>>? routeObserver;

  @override
  State<_HistoryPageView> createState() => _HistoryPageViewState();
}

class _HistoryPageViewState extends State<_HistoryPageView> with RouteAware {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route != null) widget.routeObserver?.subscribe(this, route);
  }

  @override
  void didPopNext() {
    context.read<HistoryBloc>().add(const HistoryRefreshRequested(force: true));
  }

  @override
  void dispose() {
    widget.routeObserver?.unsubscribe(this);
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    final bloc = context.read<HistoryBloc>();
    if (bloc.state is HistoryInitial) {
      bloc.add(const HistoryLoadRequested());
    }
  }

  Future<void> _refresh() async {
    final bloc = context.read<HistoryBloc>();
    if (bloc.state is HistoryLoading || bloc.state is HistoryRefreshing) return;
    final completed = bloc.stream
        .skipWhile(
          (state) => state is! HistoryRefreshing && state is! HistoryLoading,
        )
        .firstWhere(
          (state) => state is! HistoryRefreshing && state is! HistoryLoading,
          orElse: () => bloc.state,
        );
    bloc.add(const HistoryRefreshRequested());
    await completed;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: const Key('history_screen'),
      appBar: AppAppBar(
        title: 'History',
        centerTitle: false,
        automaticallyImplyLeading: false,
        actions: [
          BlocBuilder<HistoryBloc, HistoryState>(
            builder: (context, state) => AppIconButton(
              key: const Key('history_header_refresh'),
              icon: Icons.refresh,
              tooltip: 'Refresh history',
              isLoading: state is HistoryRefreshing || state is HistoryLoading,
              loadingLabel: 'Refreshing history',
              onPressed: _refresh,
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: BlocBuilder<HistoryBloc, HistoryState>(
          builder: (context, state) {
            // 1. Initial / Loading state
            if (state is HistoryLoading || state is HistoryInitial) {
              return const Center(
                child: AppLoadingIndicator(
                  key: Key('history_loading_indicator'),
                  label: 'Loading calculation history...',
                ),
              );
            }

            // 2. Fatal / Initial Error state (no runs to display)
            if (state is HistoryError && state.runs.isEmpty) {
              return LayoutBuilder(
                builder: (context, constraints) => SingleChildScrollView(
                  key: const Key('history_error_view'),
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight - AppSpacing.md * 2,
                    ),
                    child: Center(
                      child: AppCard(
                        color: AppSemanticColors.of(context).error.background,
                        child: AppStatePanel(
                          title: 'Failed to load history',
                          message: state.message,
                          status: AppStatus.error,
                          action: AppButton(
                            key: const Key('history_retry_button'),
                            label: 'Retry',
                            icon: Icons.refresh,
                            onPressed: () => context.read<HistoryBloc>().add(
                              const HistoryLoadRequested(),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }

            // 3. Empty State (no runs returned)
            if (state.currentRuns.isEmpty) {
              return HistoryRefresh(
                key: const Key('history_empty_refresh_indicator'),
                onRefresh: _refresh,
                child: LayoutBuilder(
                  builder: (context, constraints) => SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: constraints.maxHeight,
                      ),
                      child: const HistoryEmptyState(),
                    ),
                  ),
                ),
              );
            }

            // 4. Populated List with Pagination and Refresh
            return HistoryList(
              runs: state.currentRuns,
              isLoadingMore: state is HistoryLoadingMore,
              isRefreshing: state is HistoryRefreshing,
              hasMore: state.currentPagination?.hasMore ?? false,
              loadMoreError: state is HistoryError ? state.message : null,
              onRefresh: _refresh,
              onLoadMore: () {
                context.read<HistoryBloc>().add(
                  const HistoryLoadMoreRequested(),
                );
              },
              onRunTap: (runId) {
                if (widget.onRunTap != null) {
                  widget.onRunTap!(runId);
                  return;
                }
                final router = GoRouter.maybeOf(context);
                if (router != null) {
                  context.go(AppRoutes.historyDetail(runId));
                } else {
                  context.read<HistoryBloc>().add(HistoryRunRequested(runId));
                }
              },
              onRetryLoadMore: () {
                context.read<HistoryBloc>().add(
                  state is HistoryError &&
                          state.operation == HistoryOperation.refresh
                      ? const HistoryRefreshRequested()
                      : const HistoryLoadMoreRequested(),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
