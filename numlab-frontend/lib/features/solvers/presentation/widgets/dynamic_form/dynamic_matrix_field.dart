import 'package:flutter/material.dart';
import 'package:numlab_frontend/features/solvers/domain/models/models.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/dynamic_form/solver_value_field.dart';

/// Registry-driven input; keeps the established matrix wire value format.
class DynamicMatrixField extends StatelessWidget {
  const DynamicMatrixField({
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

  static String _formatMatrix(dynamic val) {
    if (val is List) {
      return val
          .map((row) => row is List ? row.join(', ') : row.toString())
          .join('\n');
    }
    return val?.toString() ?? '';
  }

  dynamic _parse(String rawText) {
    final trimmed = rawText.trim();
    if (trimmed.isEmpty) {
      return null;
    }

    var clean = trimmed;
    // Handle outer brackets e.g. [[1, 2], [3, 4]]
    if (clean.startsWith('[[') && clean.endsWith(']]')) {
      clean = clean.substring(1, clean.length - 1);
    }

    final rowLines = clean
        .split(RegExp(r'\]\s*,\s*\[|[\n;]+'))
        .map((s) => s.replaceAll('[', '').replaceAll(']', '').trim())
        .where((s) => s.isNotEmpty);

    final matrix = <List<num>>[];
    var isValid = true;

    for (final line in rowLines) {
      final row = <num>[];
      final cells = line.split(RegExp(r'[\s,]+')).where((s) => s.isNotEmpty);
      for (final cell in cells) {
        final n = num.tryParse(cell);
        if (n != null) {
          row.add(n);
        } else {
          isValid = false;
          break;
        }
      }
      if (!isValid) break;
      if (row.isNotEmpty) {
        matrix.add(row);
      }
    }

    if (isValid && matrix.isNotEmpty) {
      return matrix;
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
    format: _formatMatrix,
    multiline: true,
    hint: 'e.g.\n2.0, 1.0\n1.0, 3.0',
    helper:
        'Enter rows on new lines or separated by semicolons (e.g. 2 1; 1 3)',
  );
}
