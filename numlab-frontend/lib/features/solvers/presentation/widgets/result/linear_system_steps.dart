import 'package:flutter/material.dart';
import 'package:numlab_frontend/core/theme/theme.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/result/result_value_view.dart';
import 'package:numlab_frontend/shared/widgets/math/math_markdown.dart';
import 'package:numlab_frontend/shared/widgets/math/matrix_view.dart';
import 'package:numlab_frontend/shared/widgets/widgets.dart';

/// A bounded list keeps augmented matrices and row operations together.
class LinearSystemSteps extends StatelessWidget {
  const LinearSystemSteps({required this.iterations, super.key});
  final List<dynamic> iterations;

  @override
  Widget build(BuildContext context) => AppSection(
    title: 'Elimination & back substitution',
    subtitle: '${iterations.length} steps • Highlighted cells mark the pivot.',
    child: SizedBox(
      height: 520,
      child: ListView.separated(
        key: const PageStorageKey('linear_system_steps'),
        primary: false,
        itemCount: iterations.length,
        separatorBuilder: (_, _) => const AppGap(),
        itemBuilder: (context, index) {
          final step = iterations[index];
          if (step is! Map) return ResultValueView(value: step);
          final matrix = step['matrix'];
          final constants = step['constants'];
          final pivot = step['pivotRow'];
          return AppCard(
            key: Key('linear_step_$index'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Step ${index + 1}: ${step['phase'] ?? 'Calculation'}',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const AppGap(extent: AppSpacing.sm),
                if (step['description'] case final String description)
                  Text(description),
                if (step['equation'] case final String equation)
                  MathMarkdown(content: '\\[$equation\\]')
                else if (step['rowOperation'] case final String operation)
                  MathMarkdown(content: '\\[$operation\\]')
                else if (step['substitution'] case final String substitution)
                  MathMarkdown(content: substitution),
                if (matrix is List &&
                    matrix.isNotEmpty &&
                    matrix.every(
                      (row) => row is List && row.every((cell) => cell is num),
                    )) ...[
                  const AppGap(),
                  MatrixView(
                    rows: [for (final row in matrix) (row as List).cast<num>()],
                    constants:
                        constants is List &&
                            constants.length == matrix.length &&
                            constants.every((cell) => cell is num)
                        ? constants.cast<num>()
                        : null,
                    pivotRow: pivot is int ? pivot - 1 : null,
                    pivotColumn: pivot is int ? pivot - 1 : null,
                  ),
                ],
              ],
            ),
          );
        },
      ),
    ),
  );
}
