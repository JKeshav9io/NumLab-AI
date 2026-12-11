import 'package:flutter/material.dart';
import 'package:numlab_frontend/core/theme/theme.dart';
import 'package:numlab_frontend/features/solvers/domain/entities/solver_result.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/result/result_number_formatter.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/result/result_stat_card.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/result/result_value_view.dart';
import 'package:numlab_frontend/shared/widgets/widgets.dart';

class ResultHeaderCard extends StatelessWidget {
  const ResultHeaderCard({
    required this.result,
    this.showExecutionTime = true,
    super.key,
  });

  final SolverResult result;
  final bool showExecutionTime;

  static dynamic primaryValue(SolverResult result) {
    final structured = result.solutionVector ?? result.resultValue;
    if (structured != null) return structured;
    for (final entry in result.finalAnswer.entries) {
      if (entry.value != null && !_metadataKeys.contains(entry.key)) {
        return entry.value;
      }
    }
    return null;
  }

  static String primaryLabel(SolverResult result) {
    if (result.root != null) return 'Root';
    if (result.solutionVector != null) return 'Solution';
    if (result.method.toLowerCase().contains('interpol')) {
      return 'Interpolated value';
    }
    if (result.method.toLowerCase().contains('integr')) return 'Integral';
    if (result.method.toLowerCase().contains('derivative') ||
        result.method.toLowerCase().contains('difference')) {
      return 'Derivative';
    }
    return 'Result';
  }

  static String resultLabel(String method) {
    final normalized = method.toLowerCase();
    if (normalized.contains('root') ||
        normalized.contains('newton') ||
        normalized.contains('secant') ||
        normalized.contains('bisection') ||
        normalized.contains('regula')) {
      return 'Root found';
    }
    if (normalized.contains('interpol')) return 'Interpolated value';
    if (normalized.contains('linear') ||
        normalized.contains('jacobi') ||
        normalized.contains('seidel') ||
        normalized.contains('elimination')) {
      return 'Linear solution';
    }
    if (normalized.contains('derivative') ||
        normalized.contains('difference')) {
      return 'Derivative computed';
    }
    return 'Numerical result';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final status = _status(result);
    final tone = AppSemanticColors.of(context).status(status.status);
    final primary = primaryValue(result);
    final primaryKey = _primaryKey(result);
    final details = result.finalAnswer.entries
        .where(
          (entry) =>
              entry.key != primaryKey &&
              entry.value != null &&
              !_metadataKeys.contains(entry.key),
        )
        .toList(growable: false);

    return AppCard(
      key: const Key('solver_result_card'),
      color: theme.colorScheme.primaryContainer.withValues(alpha: 0.28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Icon(Icons.check_circle, color: tone.foreground),
              Text(
                resultLabel(result.method),
                style: theme.textTheme.titleMedium?.copyWith(
                  color: tone.foreground,
                  fontWeight: FontWeight.w700,
                ),
              ),
              AppBadge(label: result.method),
              AppBadge(
                key: const Key('workspace_numerical_status'),
                label: _statusLabel(result),
                status: status.status,
              ),
            ],
          ),
          const AppGap(),
          Semantics(
            label:
                '${primaryLabel(result)} ${ResultNumberFormatter.format(primary)}',
            child: KeyedSubtree(
              key: primaryKey == null
                  ? null
                  : Key('workspace_answer_$primaryKey'),
              child: KeyedSubtree(
                key: primaryKey == null
                    ? null
                    : Key('final_answer_$primaryKey'),
                child: Container(
                  key: const Key('solver_result_value'),
                  padding: const EdgeInsets.symmetric(
                    vertical: AppSpacing.sm,
                  ),
                  child: ResultValueView(
                    key: primaryKey == 'root'
                        ? const Key('solver_result_root')
                        : primaryKey == 'solution' ||
                              primaryKey == 'solutionVector'
                        ? const Key('solver_result_solution')
                        : null,
                    value: primary,
                    prominent: true,
                  ),
                ),
              ),
            ),
          ),
          _stats(context),
          if (details.isNotEmpty) ...[
            const AppGap(extent: AppSpacing.sm),
            const AppDivider(),
            const AppGap(extent: AppSpacing.sm),
            Text('Result details', style: theme.textTheme.titleSmall),
            const AppGap(extent: AppSpacing.sm),
            for (final entry in details)
              KeyedSubtree(
                key: Key('workspace_answer_${entry.key}'),
                child: KeyedSubtree(
                  key: Key('final_answer_${entry.key}'),
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            ResultNumberFormatter.formatKeyLabel(entry.key),
                            style: theme.textTheme.labelLarge,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Flexible(
                          child: ResultValueView(
                            key: entry.key == 'error'
                                ? const Key('solver_result_error')
                                : null,
                            value: entry.value,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _stats(BuildContext context) {
    final normalized = result.method.toLowerCase();
    final stats = <StatCard>[];
    if (normalized.contains('root') ||
        normalized.contains('newton') ||
        normalized.contains('secant') ||
        normalized.contains('bisection') ||
        normalized.contains('regula')) {
      if (result.iterationsCount != null) {
        stats.add(
          StatCard(
            key: const Key('solver_result_iterations'),
            label: 'Iterations',
            value: result.iterationsCount,
          ),
        );
      }
      if (result.error != null) {
        stats.add(StatCard(label: 'Final error', value: result.error));
      }
    } else if (normalized.contains('integr')) {
      if (result.error != null) {
        stats.add(StatCard(label: 'Estimated error', value: result.error));
      }
      if (result.input['subintervals'] != null) {
        stats.add(
          StatCard(
            label: 'Subintervals (n)',
            value: result.input['subintervals'],
          ),
        );
      }
    } else if (normalized.contains('interpol')) {
      final points = result.input['points'];
      final degree = result.finalAnswer['degree'];
      if (degree != null) {
        stats.add(StatCard(label: 'Degree', value: degree));
      } else if (points is List) {
        stats.add(StatCard(label: 'Data points', value: points.length));
      }
      if (result.input['targetX'] != null) {
        stats.add(StatCard(label: 'Target x', value: result.input['targetX']));
      }
    }
    if (showExecutionTime && result.executionTimeMs > 0) {
      stats.add(
        StatCard(
          label: 'Execution time',
          value: '${result.executionTimeMs} ms',
        ),
      );
    }
    if (stats.isEmpty) return const SizedBox.shrink();
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: stats,
    );
  }

  static String? _primaryKey(SolverResult result) {
    if (result.finalAnswer.containsKey('root')) return 'root';
    if (result.finalAnswer.containsKey('solution')) return 'solution';
    for (final key in const [
      'result',
      'integral',
      'derivative',
      'interpolatedValue',
      'predictedY',
      'estimatedDerivative',
      'approximateDerivative',
      'value',
      'y',
      'yn',
    ]) {
      if (result.finalAnswer.containsKey(key) &&
          result.finalAnswer[key] != null) {
        return key;
      }
    }
    for (final entry in result.finalAnswer.entries) {
      if (entry.value != null && !_metadataKeys.contains(entry.key)) {
        return entry.key;
      }
    }
    return null;
  }

  static _ResultStatus _status(SolverResult result) {
    final normalized = result.status?.toLowerCase();
    if (result.isConverged ||
        normalized == 'success' ||
        normalized == 'completed') {
      return const _ResultStatus(AppStatus.success, 'Converged');
    }
    if (normalized == null || normalized.isEmpty) {
      return const _ResultStatus(AppStatus.info, 'Result available');
    }
    if (normalized.contains('max') || normalized.contains('not_converged')) {
      return const _ResultStatus(AppStatus.warning, 'Not converged');
    }
    if (normalized.contains('fail') || normalized.contains('diverg')) {
      return const _ResultStatus(AppStatus.error, 'Failed');
    }
    return _ResultStatus(
      AppStatus.info,
      ResultNumberFormatter.formatKeyLabel(normalized),
    );
  }

  static String _statusLabel(SolverResult result) => _status(result).label;

  static const _metadataKeys = {
    'requestId',
    'timestamp',
    'model',
    'usage',
    'tokens',
    'executionTimeMs',
  };
}

class _ResultStatus {
  const _ResultStatus(this.status, this.label);

  final AppStatus status;
  final String label;
}
