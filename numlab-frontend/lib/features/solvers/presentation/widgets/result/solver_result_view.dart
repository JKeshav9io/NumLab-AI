import 'package:flutter/material.dart';
import 'package:numlab_frontend/core/theme/app_colors.dart';
import 'package:numlab_frontend/core/theme/app_spacing.dart';
import 'package:numlab_frontend/features/explanations/presentation/bloc/bloc.dart';
import 'package:numlab_frontend/features/explanations/presentation/widgets/widgets.dart';
import 'package:numlab_frontend/features/solvers/domain/entities/solver_result.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/charts/charts.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/result/result_header_card.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/result/result_input_list.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/result/result_summary_table.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/result/solver_explanation_view.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/result/solver_iteration_panel.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/result/solver_result_summary.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/result/solver_warnings_view.dart';

/// Reusable solver result display component.
///
/// Features:
/// - Generic presentation of calculation results across all 27 solvers.
/// - Status and convergence indicator.
/// - Primary mathematical metric callouts (root, scalar value, solution vector, error).
/// - Comprehensive `finalAnswer` key-value breakdown for arbitrary shapes.
/// - Interactive 2D graph visualization with RepaintBoundary isolation.
/// - Step-by-step mathematical/AI explanation.
/// - Tabular iteration steps breakdown.
/// - Graph-data availability indicator.
/// - Non-fatal solver warning alerts.
/// - Modular design suitable for direct reuse in History views.
class SolverResultView extends StatelessWidget {
  const SolverResultView({
    required this.result,
    this.explanationBloc,
    super.key,
  });

  final SolverResult result;
  final ExplanationBloc? explanationBloc;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isConverged = result.isConverged;

    return Card(
      key: const Key('legacy_solver_result_card'),
      color: isDark
          ? (isConverged
                ? AppColors.success.withValues(alpha: 0.12)
                : AppColors.darkCard)
          : (isConverged
                ? AppColors.success.withValues(alpha: 0.06)
                : AppColors.lightCard),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        side: BorderSide(
          color: isConverged
              ? AppColors.success.withValues(alpha: 0.4)
              : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          key: const Key('solver_result_view'),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SolverResultSummary(
              result: result,
              key: const Key('solver_result_display'),
            ),
            if (result.input.isNotEmpty)
              InputList(method: result.method, values: result.input),
            if (result.hasWarnings)
              SolverWarningsView(warnings: result.warnings),

            // 6. Interactive Graph Visualization
            if (result.hasGraphData)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.md),
                child: SolverChartView(
                  graphData: result.typedGraphData,
                  rawGraphData: result.graphData,
                  title: '${result.method} Graph',
                ),
              ),

            // 7. Iteration History Table
            if (result.hasIterations)
              SolverIterationPanel(
                key: const Key('solver_result_iterations_section'),
                iterations: result.iterations,
                method: result.method,
                finalValue: ResultHeaderCard.primaryValue(result),
                finalLabel: ResultHeaderCard.resultLabel(result.method),
              ),

            SummaryTable(result: result),

            // 8. Step-by-Step Explanation (Algorithmic)
            if (result.hasExplanation)
              SolverExplanationView(explanation: result.explanation!),

            // 9. AI Pedagogical Explanation
            AiExplanationView(
              result: result,
              explanationBloc: explanationBloc,
            ),
          ],
        ),
      ),
    );
  }
}
