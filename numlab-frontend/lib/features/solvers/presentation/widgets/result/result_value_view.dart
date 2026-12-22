import 'package:flutter/material.dart';
import 'package:numlab_frontend/core/theme/theme.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/result/result_number_formatter.dart';
import 'package:numlab_frontend/shared/widgets/feedback/app_feedback_snackbar.dart';
import 'package:numlab_frontend/shared/widgets/math/math_markdown.dart';
import 'package:numlab_frontend/shared/widgets/math/matrix_view.dart';

/// Lossless display formatting shared by live results and saved detail views.
class ResultValueView extends StatelessWidget {
  const ResultValueView({
    required this.value,
    this.prominent = false,
    super.key,
  });

  final dynamic value;
  final bool prominent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final list = value is List ? value as List<dynamic> : null;
    if (list != null && _isNumericMatrix(list)) {
      return MatrixView(
        rows: [for (final row in list) (row as List).cast<num>()],
      );
    }
    if (list != null && list.isNotEmpty && list.every(_isNum)) {
      return MatrixView(
        rows: [
          for (final cell in list) [cell as num],
        ],
      );
    }

    final map = value is Map ? value as Map<dynamic, dynamic> : null;
    if (map != null && map.isNotEmpty) {
      final matrix = map['matrix'];
      final constants = map['constants'];
      if (matrix is List &&
          _isNumericMatrix(matrix) &&
          constants is List &&
          constants.length == matrix.length &&
          constants.every(_isNum)) {
        final remaining = Map<dynamic, dynamic>.from(map)
          ..remove('matrix')
          ..remove('constants');
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Augmented system [A | b]'),
            const SizedBox(height: AppSpacing.sm),
            MatrixView(
              rows: [for (final row in matrix) (row as List).cast<num>()],
              constants: constants.cast<num>(),
            ),
            if (remaining.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              ResultValueView(value: remaining),
            ],
          ],
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final entry in map.entries)
            if (_isDisplayEntry(entry.key, entry.value))
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      ResultNumberFormatter.formatKeyLabel('${entry.key}'),
                      style: theme.textTheme.labelLarge,
                    ),
                    ResultValueView(value: entry.value),
                  ],
                ),
              ),
        ],
      );
    }

    if (list != null && list.isNotEmpty && list.every(_isString)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final item in list)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: MathMarkdown(content: item as String),
            ),
        ],
      );
    }
    if (value is String) {
      final string = value as String;
      if (string.contains(r'\') || string.contains(r'$')) {
        return MathMarkdown(content: string);
      }
    }

    final style =
        (prominent ? theme.textTheme.headlineSmall : theme.textTheme.bodyMedium)
            ?.copyWith(
              fontFamily: AppTypography.codeMono.fontFamily,
              color: prominent ? theme.colorScheme.primary : null,
              fontWeight: prominent ? FontWeight.w700 : null,
            );
    final text = Text(
      ResultNumberFormatter.format(value),
      textAlign: prominent ? TextAlign.center : TextAlign.start,
      softWrap: true,
      style: style,
    );
    if (value == null || map != null || list != null) return text;
    return _CopyableValue(value: value, child: text);
  }

  static bool _isNum(dynamic value) => value is num;

  static bool _isString(dynamic value) => value is String;

  static bool _isNumericMatrix(List<Object?> value) {
    if (value.isEmpty) return false;
    final rows = <List<Object?>>[];
    for (final row in value) {
      if (row is! List<Object?>) return false;
      rows.add(row);
    }
    if (rows.any((row) => row.isEmpty)) return false;
    if (rows.any((row) => !row.every(_isNum))) return false;
    final width = rows.first.length;
    return rows.every((row) => row.length == width);
  }

  static bool _isDisplayEntry(dynamic key, dynamic value) {
    if (value == null) return false;
    const hidden = {
      'requestId',
      'timestamp',
      'model',
      'usage',
      'tokens',
      'totalTokens',
      'executionTimeMs',
      'solverRunId',
      'includeExplanation',
      'includeGraphData',
    };
    return !hidden.contains(key);
  }
}

class _CopyableValue extends StatelessWidget {
  const _CopyableValue({required this.value, required this.child});

  final dynamic value;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'Copy value ${ResultNumberFormatter.format(value)}',
    child: GestureDetector(
      onTap: () => _copy(context),
      onLongPress: () => _copy(context),
      child: child,
    ),
  );

  Future<void> _copy(BuildContext context) async {
    await ResultNumberFormatter.copy(value);
    if (!context.mounted) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      appFeedbackSnackBar(
        context,
        status: AppStatus.info,
        message: 'Full-precision value copied',
      ),
    );
  }
}
