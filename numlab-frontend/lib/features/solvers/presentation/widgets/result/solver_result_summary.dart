import 'package:flutter/material.dart';
import 'package:numlab_frontend/features/solvers/domain/entities/solver_result.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/result/result_header_card.dart';

/// Compatibility wrapper for the shared result header used by live and saved results.
class SolverResultSummary extends StatelessWidget {
  const SolverResultSummary({
    required this.result,
    this.showExecutionTime = true,
    super.key,
  });

  final SolverResult result;
  final bool showExecutionTime;

  @override
  Widget build(BuildContext context) => ResultHeaderCard(
    key: key,
    result: result,
    showExecutionTime: showExecutionTime,
  );
}
