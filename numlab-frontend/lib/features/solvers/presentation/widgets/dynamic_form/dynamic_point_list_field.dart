import 'package:flutter/material.dart';
import 'package:numlab_frontend/features/solvers/domain/models/models.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/dynamic_form/solver_value_field.dart';

/// Registry-driven input; keeps the established pointlist wire value format.
class DynamicPointListField extends StatelessWidget {
  const DynamicPointListField({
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

  static String _formatPoints(dynamic val) {
    if (val is List) {
      return val
          .map((pt) {
            if (pt is Map) {
              final x = pt['x'];
              final y = pt['y'];
              return '$x, $y';
            }
            return pt.toString();
          })
          .join('\n');
    }
    return val?.toString() ?? '';
  }

  dynamic _parse(String rawText) {
    final trimmed = rawText.trim();
    if (trimmed.isEmpty) {
      return null;
    }

    final lines = trimmed
        .split(RegExp(r'[\n;]+'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty);

    final points = <Map<String, num>>[];
    var isValid = true;

    for (final line in lines) {
      final clean = line.replaceAll('(', '').replaceAll(')', '').trim();
      final parts = clean
          .split(RegExp(r'[\s,]+'))
          .where((s) => s.isNotEmpty)
          .toList();
      if (parts.length == 2) {
        final x = num.tryParse(parts[0]);
        final y = num.tryParse(parts[1]);
        if (x != null && y != null) {
          points.add({'x': x, 'y': y});
        } else {
          isValid = false;
          break;
        }
      } else {
        isValid = false;
        break;
      }
    }

    if (isValid && points.isNotEmpty) {
      return points;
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
    format: _formatPoints,
    multiline: true,
    hint: 'e.g.\n1.0, 2.0\n2.0, 3.0\n3.0, 5.0',
    helper: 'Enter (x, y) coordinates per line (e.g. 1.0, 2.0)',
  );
}
