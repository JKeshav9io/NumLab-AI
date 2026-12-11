import 'package:flutter/material.dart';
import 'package:numlab_frontend/core/theme/theme.dart';
import 'package:numlab_frontend/features/explanations/presentation/widgets/explanation_content.dart';
import 'package:numlab_frontend/features/history/domain/entities/history_run.dart';
import 'package:numlab_frontend/features/history/presentation/widgets/history_input_values.dart';
import 'package:numlab_frontend/features/history/presentation/widgets/history_run_metadata.dart';
import 'package:numlab_frontend/features/reports/presentation/widgets/report_actions.dart';
import 'package:numlab_frontend/features/solvers/domain/entities/solver_result.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/charts/solver_graph_panel.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/result/result_header_card.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/result/result_summary_table.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/result/solver_iteration_panel.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/result/solver_result_summary.dart';
import 'package:numlab_frontend/shared/widgets/widgets.dart';

/// Read-only persisted data. No live solver or explanation BLoC is created here.
class HistoryDetailContent extends StatefulWidget {
  const HistoryDetailContent({required this.run, super.key});
  final HistoryRun run;

  @override
  State<HistoryDetailContent> createState() => _HistoryDetailContentState();
}

class _HistoryDetailContentState extends State<HistoryDetailContent> {
  late SolverResult _result;
  late bool _hasDifferentInputs;

  void _resolve() {
    _result = widget.run.toSolverResult();
    _hasDifferentInputs =
        _result.input.isNotEmpty &&
        _result.input.toString() != widget.run.inputPayload.toString();
  }

  @override
  void initState() {
    super.initState();
    _resolve();
  }

  @override
  void didUpdateWidget(HistoryDetailContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.run, widget.run)) {
      _resolve();
    }
  }

  @override
  Widget build(BuildContext context) {
    final run = widget.run;
    final category = HistoryRunMetadata.configuration(run)?.category;
    final original = run.outputPayload['explanation'];
    final hasDeterministic =
        original is Map || (original is String && original.isNotEmpty);
    return SingleChildScrollView(
      key: PageStorageKey('history_detail_${run.id}'),
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        key: const Key('history_detail_solver_result_view'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppSection(
            title: HistoryRunMetadata.method(run),
            subtitle:
                '${category?.displayName ?? run.method} | ${HistoryRunMetadata.date(run.createdAt)}',
            trailing: const AppBadge(
              label: 'Saved calculation',
              icon: Icons.history,
            ),
            child: const Text(
              'Saved inputs and numerical results from this calculation.',
            ),
          ),
          const AppGap(),
          SolverResultSummary(
            result: _result,
            showExecutionTime:
                run.outputPayload['executionTimeMs'] != null ||
                run.outputPayload['executionTime'] != null,
          ),
          for (final warning in _result.warnings) ...[
            const AppGap(extent: AppSpacing.sm),
            AppNotice(status: AppStatus.warning, message: warning),
          ],
          const AppGap(extent: AppSpacing.lg),
          AppSection(
            title: 'Original inputs',
            child: run.inputPayload.isEmpty
                ? const AppCard(
                    child: Text('No original input parameters were saved.'),
                  )
                : HistoryInputValues(
                    method: run.method,
                    values: run.inputPayload,
                  ),
          ),
          if (_hasDifferentInputs) ...[
            const AppGap(),
            AppSection(
              title: 'Inputs recorded in result',
              child: HistoryInputValues(
                method: run.method,
                values: _result.input,
              ),
            ),
          ],
          const AppGap(),
          if (_result.hasIterations) ...[
            const AppGap(extent: AppSpacing.lg),
            SolverIterationPanel(
              iterations: _result.iterations,
              method: _result.method,
              finalValue: ResultHeaderCard.primaryValue(_result),
              finalLabel: ResultHeaderCard.resultLabel(_result.method),
            ),
            const AppGap(extent: AppSpacing.lg),
            SummaryTable(result: _result),
          ],
          if (hasDeterministic && _result.hasExplanation) ...[
            const AppGap(extent: AppSpacing.lg),
            AppSection(
              title: 'Method explanation',
              subtitle:
                  'Deterministic explanation saved with the numerical result.',
              child: AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_result.explanation!.summary.isNotEmpty)
                      ExplanationContent(content: _result.explanation!.summary),
                    for (final entry
                        in _result.explanation!.steps.asMap().entries) ...[
                      const AppGap(),
                      AppSection(
                        title: 'Step ${entry.key + 1}',
                        child: ExplanationContent(content: entry.value),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
          const AppGap(extent: AppSpacing.lg),
          if (_result.hasGraphData)
            SolverGraphPanel(
              result: _result,
              unavailableMessage:
                  'The saved graph contains no valid coordinates. The numerical result remains available above.',
            )
          else
            const AppCard(
              child: AppStatePanel(
                title: 'No saved graph',
                message: 'No graph was saved with this calculation.',
                icon: Icons.show_chart,
              ),
            ),
          const AppGap(extent: AppSpacing.lg),
          if (run.aiExplanations.isEmpty)
            const AppCard(
              child: AppStatePanel(
                title: 'No saved AI explanation',
                message: 'No AI explanation was saved with this calculation.',
                icon: Icons.auto_awesome,
              ),
            )
          else
            AppSection(
              key: const Key('history_saved_ai_explanation'),
              title: 'Saved AI Explanation',
              subtitle:
                  'Previously generated text saved with this calculation.',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final explanation in run.aiExplanations) ...[
                    AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Wrap(
                            spacing: AppSpacing.sm,
                            runSpacing: AppSpacing.sm,
                            children: [
                              AppBadge(label: explanation.focusMode),
                              AppBadge(
                                label: HistoryRunMetadata.date(
                                  explanation.createdAt,
                                ),
                              ),
                            ],
                          ),
                          const AppGap(),
                          if (explanation.responseText.trim().isEmpty)
                            const Text(
                              'The saved explanation contains no text.',
                            )
                          else
                            ExplanationContent(
                              content: explanation.responseText,
                            ),
                        ],
                      ),
                    ),
                    const AppGap(extent: AppSpacing.sm),
                  ],
                ],
              ),
            ),
          const AppGap(extent: AppSpacing.lg),
          ReportActions(key: ValueKey(run.id), run: run),
        ],
      ),
    );
  }
}
