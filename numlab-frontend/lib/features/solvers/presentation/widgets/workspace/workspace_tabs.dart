import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:numlab_frontend/core/theme/theme.dart';
import 'package:numlab_frontend/features/solvers/presentation/bloc/workspace_view_bloc.dart';
import 'package:numlab_frontend/shared/widgets/widgets.dart';

/// Keeps automatic Results selection visible when enlarged labels need scrolling.
class WorkspaceTabs extends StatefulWidget {
  const WorkspaceTabs({super.key});
  @override
  State<WorkspaceTabs> createState() => _WorkspaceTabsState();
}

class _WorkspaceTabsState extends State<WorkspaceTabs> {
  final Map<WorkspaceView, GlobalKey> _labels = {
    for (final view in WorkspaceView.values) view: GlobalKey(),
  };

  void _reveal(WorkspaceView view) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final label = _labels[view]!.currentContext;
      if (label == null) return;
      unawaited(
        Scrollable.ensureVisible(
          label,
          alignment: .5,
          duration: AppMotion.duration(context, AppMotion.selection),
          curve: AppMotion.curve,
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) =>
      BlocConsumer<WorkspaceViewBloc, WorkspaceViewState>(
        listenWhen: (previous, current) =>
            previous.selected != current.selected,
        listener: (_, state) => _reveal(state.selected),
        builder: (context, state) => AppSegmentedControl<WorkspaceView>(
          key: const Key('workspace_tabs'),
          expanded: true,
          value: state.selected,
          segments: [
            for (final view in WorkspaceView.values)
              ButtonSegment(
                value: view,
                label: Text(switch (view) {
                  WorkspaceView.input => 'Input',
                  WorkspaceView.results => 'Results',
                  WorkspaceView.graph => 'Graph',
                  WorkspaceView.ai => 'AI',
                }, key: _labels[view]),
              ),
          ],
          onChanged: (view) {
            FocusScope.of(context).unfocus();
            context.read<WorkspaceViewBloc>().add(WorkspaceViewSelected(view));
          },
        ),
      );
}
