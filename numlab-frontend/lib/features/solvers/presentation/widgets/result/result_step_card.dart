import 'package:flutter/material.dart';
import 'package:numlab_frontend/core/theme/theme.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/result/result_number_formatter.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/result/result_value_view.dart';
import 'package:numlab_frontend/shared/widgets/widgets.dart';

class StepCard extends StatelessWidget {
  const StepCard({
    required this.index,
    required this.values,
    this.isFinal = false,
    this.finalValue,
    this.finalLabel = 'Final result',
    super.key,
  });

  final int index;
  final Map<String, dynamic> values;
  final bool isFinal;
  final dynamic finalValue;
  final String finalLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final formula = _firstString(const [
      'formulaTemplate',
      'formula',
      'equation',
      'rowOperation',
    ]);
    final substitution = _firstString(const ['substitution']);
    final decision = _firstString(
      const ['decision', 'reason', 'message', 'status'],
    );
    final tangentPoints = values['tangentPoints'];
    final detailEntries = values.entries
        .where((entry) => _isDetailEntry(entry.key, entry.value))
        .take(6)
        .toList(growable: false);

    return AppCard(
      color: isFinal
          ? theme.colorScheme.primaryContainer.withValues(alpha: 0.42)
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              AppBadge(label: isFinal ? finalLabel : 'Step $index'),
              if (values['phase'] is String)
                AppBadge(
                  label: ResultNumberFormatter.formatKeyLabel(
                    values['phase'] as String,
                  ),
                ),
            ],
          ),
          if (formula != null) ...[
            const AppGap(extent: AppSpacing.sm),
            Text('Formula', style: theme.textTheme.labelLarge),
            const AppGap(extent: AppSpacing.xs),
            SelectableText(formula, style: theme.textTheme.bodyMedium),
          ],
          if (substitution != null) ...[
            const AppGap(extent: AppSpacing.sm),
            Text('Substitution', style: theme.textTheme.labelLarge),
            const AppGap(extent: AppSpacing.xs),
            SelectableText(substitution, style: theme.textTheme.bodyMedium),
          ],
          if (tangentPoints != null) ...[
            const AppGap(extent: AppSpacing.sm),
            Text('Tangent points', style: theme.textTheme.labelLarge),
            const AppGap(extent: AppSpacing.xs),
            ResultValueView(value: tangentPoints),
          ],
          if (detailEntries.isNotEmpty) ...[
            const AppGap(extent: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.lg,
              runSpacing: AppSpacing.sm,
              children: [
                for (final entry in detailEntries)
                  _DetailValue(label: entry.key, value: entry.value),
              ],
            ),
          ],
          if (decision != null) ...[
            const AppGap(extent: AppSpacing.sm),
            Text(
              decision,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
          if (isFinal && finalValue != null) ...[
            const AppGap(extent: AppSpacing.sm),
            DecoratedBox(
              decoration: BoxDecoration(
                color: theme.colorScheme.primary.withValues(alpha: 0.12),
                borderRadius: AppRadii.control,
              ),
              child: Padding(
                padding: AppSpacing.control,
                child: ResultValueView(value: finalValue, prominent: true),
              ),
            ),
          ],
        ],
      ),
    );
  }

  String? _firstString(List<String> keys) {
    for (final key in keys) {
      final value = values[key];
      if (value is String && value.trim().isNotEmpty) return value.trim();
    }
    return null;
  }

  static bool _isDetailEntry(String key, dynamic value) {
    if (value == null ||
        key == 'step' ||
        key == 'iteration' ||
        key == 'phase' ||
        key == 'formulaTemplate' ||
        key == 'formula' ||
        key == 'equation' ||
        key == 'rowOperation' ||
        key == 'substitution' ||
        key == 'tangentPoints' ||
        key == 'description' ||
        key == 'reason' ||
        key == 'message' ||
        key == 'status' ||
        key == 'decision' ||
        key == 'matrix' ||
        key == 'constants' ||
        key == 'formulas') {
      return false;
    }
    return value is num || value is String || value is bool;
  }
}

class _DetailValue extends StatelessWidget {
  const _DetailValue({required this.label, required this.value});

  final String label;
  final dynamic value;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minWidth: 88, maxWidth: 180),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          ResultNumberFormatter.formatKeyLabel(label),
          style: Theme.of(context).textTheme.labelSmall,
        ),
        const SizedBox(height: AppSpacing.xs),
        ResultValueView(value: value),
      ],
    ),
  );
}
