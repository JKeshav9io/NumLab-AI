import 'package:flutter/material.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/result/result_input_list.dart';

/// Compatibility wrapper for the shared input presentation used by saved results.
class HistoryInputValues extends StatelessWidget {
  const HistoryInputValues({
    required this.method,
    required this.values,
    super.key,
  });

  final String method;
  final Map<String, dynamic> values;

  @override
  Widget build(BuildContext context) => InputList(
    method: method,
    values: values,
    showSection: false,
  );
}
