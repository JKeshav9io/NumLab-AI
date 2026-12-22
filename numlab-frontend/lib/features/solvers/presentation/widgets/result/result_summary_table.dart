import 'package:flutter/material.dart';
import 'package:numlab_frontend/core/theme/theme.dart';
import 'package:numlab_frontend/features/solvers/domain/entities/solver_result.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/result/result_header_card.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/result/result_number_formatter.dart';
import 'package:numlab_frontend/shared/widgets/widgets.dart';

class SummaryTable extends StatelessWidget {
  const SummaryTable({required this.result, super.key});

  final SolverResult result;

  @override
  Widget build(BuildContext context) {
    final rows = <MapEntry<String, dynamic>>[
      MapEntry('Method', result.method),
      if (_interval != null) MapEntry('Input / Interval', _interval),
      MapEntry('Result', ResultHeaderCard.primaryValue(result)),
      if (result.error != null) MapEntry('Error', result.error),
      if (result.iterationsCount != null)
        MapEntry('Iterations', result.iterationsCount),
      if (result.executionTimeMs > 0)
        MapEntry('Execution time', '${result.executionTimeMs} ms'),
    ];
    return AppSection(
      title: 'Summary',
      child: AppCard(
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            for (var index = 0; index < rows.length; index++) ...[
              if (index > 0) const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.sm,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 4,
                      child: Text(
                        rows[index].key,
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      flex: 6,
                      child: Text(
                        ResultNumberFormatter.format(rows[index].value),
                        textAlign: TextAlign.end,
                        softWrap: true,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String? get _interval {
    final lower = result.input['lowerBound'] ?? result.input['a'];
    final upper = result.input['upperBound'] ?? result.input['b'];
    if (lower == null || upper == null) return null;
    return '[${ResultNumberFormatter.format(lower)}, ${ResultNumberFormatter.format(upper)}]';
  }
}
