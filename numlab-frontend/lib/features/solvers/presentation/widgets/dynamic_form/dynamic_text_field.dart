import 'package:flutter/material.dart';
import 'package:numlab_frontend/features/solvers/domain/models/models.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/dynamic_form/solver_value_field.dart';

/// Registry-driven input; keeps the established text wire value format.
class DynamicTextField extends StatelessWidget {
  const DynamicTextField({
    required this.config,
    required this.value,
    required this.onChanged,
    this.errorText,
    this.enabled = true,
    this.lastInput = false,
    super.key,
  });

  final SolverInputFieldConfig config;
  final dynamic value;
  final String? errorText;
  final ValueChanged<dynamic> onChanged;
  final bool enabled;
  final bool lastInput;

  static String _formatInitialValue(dynamic val) {
    if (val == null) return '';
    return val.toString();
  }

  dynamic _parse(String rawText) {
    final trimmed = rawText.trim();
    if (trimmed.isEmpty) {
      return null;
    }

    switch (config.type) {
      case SolverInputFieldType.equation:
        return rawText;
      case SolverInputFieldType.number:
        final parsed = num.tryParse(trimmed);
        return parsed ?? trimmed;
      case SolverInputFieldType.integer:
        final parsed = int.tryParse(trimmed);
        return parsed ?? trimmed;
      case SolverInputFieldType.boolean:
      case SolverInputFieldType.select:
      case SolverInputFieldType.matrix:
      case SolverInputFieldType.vector:
      case SolverInputFieldType.pointList:
        return rawText;
    }
  }

  @override
  Widget build(BuildContext context) => SolverValueField(
    config: config,
    value: value,
    onChanged: onChanged,
    errorText: errorText,
    enabled: enabled,
    lastInput: lastInput,
    parse: _parse,
    format: _formatInitialValue,
  );
}
