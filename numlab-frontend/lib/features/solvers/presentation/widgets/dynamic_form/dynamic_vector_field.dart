import 'package:flutter/material.dart';
import 'package:numlab_frontend/features/solvers/domain/models/models.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/dynamic_form/solver_value_field.dart';

/// Registry-driven input; keeps the established vector wire value format.
class DynamicVectorField extends StatelessWidget {
  const DynamicVectorField({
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

  static String _formatVector(dynamic val) {
    if (val is List) {
      return val.join(', ');
    }
    return val?.toString() ?? '';
  }

  dynamic _parse(String rawText) {
    final trimmed = rawText.trim();
    if (trimmed.isEmpty) {
      return null;
    }

    var clean = trimmed;
    if (clean.startsWith('[') && clean.endsWith(']')) {
      clean = clean.substring(1, clean.length - 1).trim();
    }
    if (clean.isEmpty) {
      return const <num>[];
    }

    final parts = clean.split(RegExp(r'[\s,]+')).where((s) => s.isNotEmpty);
    final parsedList = <num>[];
    var isValid = true;
    for (final part in parts) {
      final n = num.tryParse(part);
      if (n != null) {
        parsedList.add(n);
      } else {
        isValid = false;
        break;
      }
    }

    if (isValid) {
      return parsedList;
    } else {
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
    format: _formatVector,
    hint: 'e.g. 1.0, 2.0, 3.0',
    helper: 'Enter numbers separated by commas or spaces',
  );
}
