import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:numlab_frontend/core/theme/theme.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/result/linear_system_steps.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/result/result_data_points_table.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/result/result_step_card.dart';
import 'package:numlab_frontend/shared/widgets/widgets.dart';

/// Displays solver iterations as readable vertical cards and a compact numeric table.
class SolverIterationPanel extends StatelessWidget {
  const SolverIterationPanel({
    required this.iterations,
    this.method = '',
    this.finalValue,
    this.finalLabel = 'Final result',
    super.key,
  });

  final List<dynamic> iterations;
  final String method;
  final dynamic finalValue;
  final String finalLabel;

  @override
  Widget build(BuildContext context) {
    if (iterations.any(_isLinearSystemRow)) {
      return LinearSystemSteps(iterations: iterations);
    }
    if (iterations.isEmpty) return const SizedBox.shrink();

    return AppSection(
      title: 'Step-by-step Solution',
      subtitle: '${iterations.length} calculation steps',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: math
                .min(680, math.max(220, iterations.length * 156))
                .toDouble(),
            child: ListView.separated(
              key: const PageStorageKey('workspace_iteration_rows'),
              primary: false,
              itemCount: iterations.length,
              separatorBuilder: (_, _) => const AppGap(extent: AppSpacing.sm),
              itemBuilder: (context, index) {
                final values = _asValues(iterations[index]);
                final isFinal = index == iterations.length - 1;
                return StepCard(
                  key: Key('workspace_iteration_$index'),
                  index: index + 1,
                  values: values,
                  isFinal: isFinal,
                  finalLabel: finalLabel,
                  finalValue: isFinal ? finalValue : null,
                );
              },
            ),
          ),
          const AppGap(extent: AppSpacing.lg),
          DataPointsTable(method: method, iterations: iterations),
        ],
      ),
    );
  }

  static bool _isLinearSystemRow(dynamic row) =>
      row is Map &&
      const {
        'pivot',
        'elimination',
        'back-substitution',
      }.contains(row['phase']);

  static Map<String, dynamic> _asValues(dynamic row) {
    if (row is Map) {
      return {
        for (final entry in row.entries) '${entry.key}': entry.value,
      };
    }
    return {'value': row};
  }
}
