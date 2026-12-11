import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:numlab_frontend/core/theme/theme.dart';
import 'package:numlab_frontend/features/explanations/presentation/widgets/explanation_content.dart';
import 'package:numlab_frontend/features/solvers/domain/entities/solver_result.dart';
import 'package:numlab_frontend/features/solvers/presentation/bloc/workspace_view_bloc.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/result/result_header_card.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/result/result_input_list.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/result/result_summary_table.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/result/solver_iteration_panel.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/result/solver_result_summary.dart';
import 'package:numlab_frontend/shared/widgets/widgets.dart';

class SolverResultsPanel extends StatelessWidget {
  const SolverResultsPanel({required this.result, super.key});
  final SolverResult result;

  @override
  Widget build(BuildContext context) => Column(
    key: const Key('solver_result_view'),
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SolverResultSummary(result: result),
      if (result.hasWarnings) ...[
        const AppGap(),
        for (var index = 0; index < result.warnings.length; index++)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: AppNotice(
              key: Key('workspace_warning_$index'),
              status: AppStatus.warning,
              message: result.warnings[index],
            ),
          ),
      ],
      if (result.input.isNotEmpty) ...[
        const AppGap(extent: AppSpacing.lg),
        InputList(method: result.method, values: result.input),
      ],
      if (result.hasIterations) ...[
        const AppGap(extent: AppSpacing.lg),
        SolverIterationPanel(
          iterations: result.iterations,
          method: result.method,
          finalValue: ResultHeaderCard.primaryValue(result),
          finalLabel: ResultHeaderCard.resultLabel(result.method),
        ),
      ],
      const AppGap(extent: AppSpacing.lg),
      SummaryTable(result: result),
      if (result.hasExplanation) ...[
        const AppGap(extent: AppSpacing.lg),
        AppSection(
          title: 'Method explanation',
          subtitle: 'Deterministic explanation returned by the solver.',
          child: AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (result.explanation!.summary.isNotEmpty)
                  ExplanationContent(content: result.explanation!.summary),
                for (final entry in result.explanation!.steps.asMap().entries)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.md),
                    child: AppSection(
                      title: 'Step ${entry.key + 1}',
                      child: ExplanationContent(content: entry.value),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
      const AppGap(extent: AppSpacing.lg),
      Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.sm,
        children: [
          AppButton(
            label: 'View graph',
            icon: Icons.show_chart,
            variant: AppButtonVariant.outlined,
            onPressed: () => context.read<WorkspaceViewBloc>().add(
              const WorkspaceViewSelected(WorkspaceView.graph),
            ),
          ),
          AppButton(
            label: 'Explain with AI',
            icon: Icons.auto_awesome,
            onPressed: () => context.read<WorkspaceViewBloc>().add(
              const WorkspaceViewSelected(WorkspaceView.ai),
            ),
          ),
        ],
      ),
    ],
  );
}
