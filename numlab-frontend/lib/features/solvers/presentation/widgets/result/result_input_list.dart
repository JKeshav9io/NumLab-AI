import 'package:flutter/material.dart';
import 'package:numlab_frontend/core/theme/theme.dart';
import 'package:numlab_frontend/features/solvers/domain/models/solver_method_registry.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/result/result_number_formatter.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/result/result_value_view.dart';
import 'package:numlab_frontend/shared/widgets/widgets.dart';

class InputList extends StatelessWidget {
  const InputList({
    required this.method,
    required this.values,
    this.showSection = true,
    this.title = 'Inputs',
    super.key,
  });

  final String method;
  final Map<String, dynamic> values;
  final bool showSection;
  final String title;

  @override
  Widget build(BuildContext context) {
    final entries = values.entries
        .where((entry) => _hasDisplayValue(entry.value))
        .toList(growable: false);
    if (entries.isEmpty) return const SizedBox.shrink();

    final config = SolverMethodRegistry.getById(method);
    final labels = <String, String>{};
    if (config != null) {
      for (final field in config.fields) {
        labels[field.name] = field.label;
      }
    }

    final children = <Widget>[];
    for (var index = 0; index < entries.length; index++) {
      if (index > 0) children.add(const AppDivider());
      children
        ..add(
          Text(
            labels[entries[index].key] ??
                ResultNumberFormatter.formatKeyLabel(entries[index].key),
            style: Theme.of(context).textTheme.labelLarge,
          ),
        )
        ..add(const AppGap(extent: AppSpacing.xs))
        ..add(ResultValueView(value: entries[index].value));
    }

    final card = AppCard(
      child: SelectionArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    );
    return showSection ? AppSection(title: title, child: card) : card;
  }

  static bool _hasDisplayValue(dynamic value) {
    if (value == null) return false;
    if (value is String) return value.trim().isNotEmpty;
    if (value is Iterable) return value.isNotEmpty;
    if (value is Map) return value.isNotEmpty;
    return true;
  }
}
