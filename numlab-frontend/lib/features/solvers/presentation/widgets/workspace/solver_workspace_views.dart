import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:numlab_frontend/core/theme/theme.dart';
import 'package:numlab_frontend/features/explanations/presentation/widgets/ai_explanation_view.dart';
import 'package:numlab_frontend/features/solvers/domain/entities/solver_result.dart';
import 'package:numlab_frontend/features/solvers/presentation/bloc/bloc.dart';
import 'package:numlab_frontend/features/solvers/presentation/bloc/workspace_view_bloc.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/charts/solver_graph_panel.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/result/solver_results_panel.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/workspace/workspace_tabs.dart';
import 'package:numlab_frontend/shared/widgets/widgets.dart';

/// Wraps the existing input subtree without changing its keys or controllers.
/// Each result owns its visited graph/AI elements until the form clears it.
class SolverWorkspaceViews extends StatelessWidget {
  const SolverWorkspaceViews({required this.input, super.key});
  final Widget input;

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => WorkspaceViewBloc(),
    child: BlocListener<SolverFormBloc, SolverFormState>(
      listenWhen: (previous, current) =>
          !identical(previous.result, current.result) ||
          previous.config?.id != current.config?.id,
      listener: (context, state) => context.read<WorkspaceViewBloc>().add(
        WorkspaceResultChanged(available: state.result != null),
      ),
      child: BlocSelector<WorkspaceViewBloc, WorkspaceViewState, bool>(
        selector: (state) => state.selected == WorkspaceView.input,
        builder: (context, onInput) => PopScope(
          canPop: onInput,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop && !onInput) {
              context.read<WorkspaceViewBloc>().add(
                const WorkspaceViewSelected(WorkspaceView.input),
              );
            }
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.sm,
                  AppSpacing.md,
                  AppSpacing.sm,
                ),
                child: WorkspaceTabs(),
              ),
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    BlocBuilder<WorkspaceViewBloc, WorkspaceViewState>(
                      builder: (context, state) => _RetainedView(
                        visible: state.selected == WorkspaceView.input,
                        child: input,
                      ),
                    ),
                    BlocSelector<
                      SolverFormBloc,
                      SolverFormState,
                      SolverResult?
                    >(
                      selector: (state) => state.result,
                      builder: (context, result) => result == null
                          ? const _EmptyResult()
                          : _CompletedViews(
                              key: ObjectKey(result),
                              result: result,
                            ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _EmptyResult extends StatelessWidget {
  const _EmptyResult();
  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<WorkspaceViewBloc, WorkspaceViewState>(
    builder: (context, state) => _RetainedView(
      visible: state.selected != WorkspaceView.input,
      child: SingleChildScrollView(
        padding: AppSpacing.page,
        child: AppStatePanel(
          title: 'No result to display',
          message:
              'Run a solver to see the numerical result, graph and explanation here.',
          icon: Icons.calculate_outlined,
          action: AppButton(
            label: 'Go to Input',
            onPressed: () => context.read<WorkspaceViewBloc>().add(
              const WorkspaceViewSelected(WorkspaceView.input),
            ),
          ),
        ),
      ),
    ),
  );
}

class _CompletedViews extends StatefulWidget {
  const _CompletedViews({required this.result, super.key});
  final SolverResult result;
  @override
  State<_CompletedViews> createState() => _CompletedViewsState();
}

class _CompletedViewsState extends State<_CompletedViews> {
  final _scrollBucket = PageStorageBucket();
  // Lazy widget creation; Offstage retains mounted elements and scroll positions.
  late final Widget _results = SolverResultsPanel(result: widget.result);
  late final Widget _graph = SolverGraphPanel(result: widget.result);
  late final Widget _ai = AiExplanationView(
    result: widget.result,
    workspaceStyle: true,
  );

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<WorkspaceViewBloc, WorkspaceViewState>(
        builder: (context, state) => PageStorage(
          bucket: _scrollBucket,
          child: Stack(
            fit: StackFit.expand,
            children: [
              for (final view in [
                WorkspaceView.results,
                WorkspaceView.graph,
                WorkspaceView.ai,
              ])
                if (state.visited.contains(view))
                  _RetainedView(
                    key: ValueKey(view),
                    visible: state.selected == view,
                    child: SingleChildScrollView(
                      key: PageStorageKey('workspace_${view.name}_scroll'),
                      padding: AppSpacing.page,
                      child: switch (view) {
                        WorkspaceView.results => _results,
                        WorkspaceView.graph => _graph,
                        WorkspaceView.ai => _ai,
                        WorkspaceView.input => const SizedBox.shrink(),
                      },
                    ),
                  ),
            ],
          ),
        ),
      );
}

class _RetainedView extends StatelessWidget {
  const _RetainedView({required this.visible, required this.child, super.key});
  final bool visible;
  final Widget child;
  @override
  Widget build(BuildContext context) => Offstage(
    offstage: !visible,
    child: TickerMode(
      enabled: visible,
      child: ExcludeFocus(excluding: !visible, child: child),
    ),
  );
}
