import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:numlab_frontend/core/router/app_router.dart';
import 'package:numlab_frontend/core/theme/app_semantic_colors.dart';
import 'package:numlab_frontend/features/history/domain/entities/history_run.dart';
import 'package:numlab_frontend/features/history/presentation/bloc/bloc.dart';
import 'package:numlab_frontend/features/history/presentation/widgets/history_detail_content.dart';
import 'package:numlab_frontend/injection_container.dart';
import 'package:numlab_frontend/shared/widgets/widgets.dart';

/// Read-only historical calculation with the existing route and BLoC lifetime.
class HistoryDetailPage extends StatelessWidget {
  const HistoryDetailPage({
    required this.runId,
    this.bloc,
    super.key,
  });

  /// Unique UUID of the historical calculation run.
  final String runId;

  /// Optional pre-configured BLoC instance (e.g. for testing).
  final HistoryBloc? bloc;

  static void _navigateBack(BuildContext context) {
    if (GoRouter.maybeOf(context)?.canPop() ?? Navigator.canPop(context)) {
      if (GoRouter.maybeOf(context) != null) {
        context.pop();
      } else {
        Navigator.of(context).pop();
      }
    } else {
      final router = GoRouter.maybeOf(context);
      if (router != null) {
        context.go(AppRoutes.history);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (bloc != null) {
      return BlocProvider<HistoryBloc>.value(
        value: bloc!,
        child: _HistoryDetailPageView(runId: runId),
      );
    }

    if (sl.isRegistered<HistoryBloc>()) {
      return BlocProvider<HistoryBloc>(
        create: (_) => sl<HistoryBloc>(),
        child: _HistoryDetailPageView(runId: runId),
      );
    }

    // Fallback if GetIt is uninitialized in standalone router tests
    return Scaffold(
      key: const Key('history_detail_screen'),
      appBar: AppAppBar(
        title: 'Calculation Detail',
        leading: IconButton(
          key: const Key('history_detail_back_button'),
          tooltip: 'Back to history',
          icon: const Icon(Icons.arrow_back),
          onPressed: () => _navigateBack(context),
        ),
      ),
      body: PopScope(
        canPop:
            GoRouter.maybeOf(context)?.canPop() ?? Navigator.canPop(context),
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) {
            final router = GoRouter.maybeOf(context);
            if (router != null) {
              context.go(AppRoutes.history);
            }
          }
        },
        child: const Center(
          child: Text('History Detail Screen'),
        ),
      ),
    );
  }
}

class _HistoryDetailPageView extends StatefulWidget {
  const _HistoryDetailPageView({required this.runId});

  final String runId;

  @override
  State<_HistoryDetailPageView> createState() => _HistoryDetailPageViewState();
}

class _HistoryDetailPageViewState extends State<_HistoryDetailPageView> {
  @override
  void initState() {
    super.initState();
    _checkAndFetch();
  }

  @override
  void didUpdateWidget(covariant _HistoryDetailPageView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.runId != widget.runId) {
      _checkAndFetch();
    }
  }

  void _checkAndFetch() {
    if (widget.runId.trim().isEmpty) return;

    final bloc = context.read<HistoryBloc>();
    final state = bloc.state;

    final isAlreadyLoaded =
        state is HistoryDetailLoaded && state.run.id == widget.runId;
    final isAlreadyLoading =
        state is HistoryDetailLoading && state.runId == widget.runId;

    if (!isAlreadyLoaded && !isAlreadyLoading) {
      bloc.add(HistoryRunRequested(widget.runId));
    }
  }

  Widget _buildRunResult(HistoryRun run) => HistoryDetailContent(
    key: ValueKey(run.id),
    run: run,
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: const Key('history_detail_screen'),
      appBar: AppAppBar(
        title: 'Calculation Detail',
        leading: IconButton(
          key: const Key('history_detail_back_button'),
          tooltip: 'Back to history',
          icon: const Icon(Icons.arrow_back),
          onPressed: () => HistoryDetailPage._navigateBack(context),
        ),
      ),
      body: PopScope(
        canPop:
            GoRouter.maybeOf(context)?.canPop() ?? Navigator.canPop(context),
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) {
            final router = GoRouter.maybeOf(context);
            if (router != null) {
              context.go(AppRoutes.history);
            }
          }
        },
        child: SafeArea(
          child: BlocBuilder<HistoryBloc, HistoryState>(
            builder: (context, state) {
              // 0. Invalid run ID guard
              if (widget.runId.trim().isEmpty) {
                return SingleChildScrollView(
                  key: const Key('history_detail_invalid_id_view'),
                  child: Center(
                    child: AppStatePanel(
                      title: 'Invalid calculation ID.',
                      message: 'Open a saved calculation from History.',
                      status: AppStatus.error,
                      action: AppButton(
                        key: const Key('history_detail_back_to_history_button'),
                        label: 'Back to History',
                        icon: Icons.arrow_back,
                        onPressed: () =>
                            HistoryDetailPage._navigateBack(context),
                      ),
                    ),
                  ),
                );
              }

              // 1. Loading state specifically for this run
              if (state is HistoryDetailLoading &&
                  state.runId == widget.runId) {
                return const Center(
                  child: AppLoadingIndicator(
                    key: Key('history_detail_loading_indicator'),
                    label: 'Loading calculation details...',
                  ),
                );
              }

              // 2. Success state: run detail loaded for this runId
              if (state is HistoryDetailLoaded &&
                  state.run.id == widget.runId) {
                return _buildRunResult(state.run);
              }

              // 3. Fallback success state if selectedRun matches
              if (state is HistoryLoaded &&
                  state.selectedRun != null &&
                  state.selectedRun!.id == widget.runId) {
                return _buildRunResult(state.selectedRun!);
              }

              // 4. Error state
              if (state is HistoryError) {
                return SingleChildScrollView(
                  key: const Key('history_detail_error_view'),
                  child: Center(
                    child: AppStatePanel(
                      title: 'Failed to load calculation',
                      message: state.message,
                      status: AppStatus.error,
                      action: AppButton(
                        key: const Key('history_detail_retry_button'),
                        label: 'Retry',
                        icon: Icons.refresh,
                        onPressed: () => context.read<HistoryBloc>().add(
                          HistoryRunRequested(widget.runId),
                        ),
                      ),
                    ),
                  ),
                );
              }

              // Default fallback: initial loading indicator
              return const Center(
                child: AppLoadingIndicator(
                  key: Key('history_detail_loading_indicator'),
                  label: 'Loading calculation details...',
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
