import 'package:flutter/material.dart';
import 'package:numlab_frontend/core/theme/theme.dart';
import 'package:numlab_frontend/features/solvers/domain/models/models.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/dynamic_form/solver_input_field.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/solver_layout.dart';
import 'package:numlab_frontend/shared/widgets/widgets.dart';

/// Keeps each keyed field's ancestry stable when the available width changes.
class SolverFieldSection extends StatelessWidget {
  const SolverFieldSection({
    required this.title,
    required this.fields,
    this.description,
    this.columns = false,
    super.key,
  });

  final String title;
  final String? description;
  final List<SolverInputField> fields;
  final bool columns;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.md),
    child: AppCard(
      child: AppSection(
        title: title,
        subtitle: description,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final paired =
                columns &&
                constraints.maxWidth >= SolverLayout.fieldColumnsWidth &&
                MediaQuery.textScalerOf(context).scale(1) <=
                    AppDimensions.largeTextThreshold;
            bool numeric(SolverInputField field) =>
                field.field.type == SolverInputFieldType.number ||
                field.field.type == SolverInputFieldType.integer;
            final children = <Widget>[];
            var halfRow = false;
            for (var index = 0; index < fields.length; index++) {
              final field = fields[index];
              final half =
                  paired &&
                  numeric(field) &&
                  (halfRow ||
                      (index + 1 < fields.length &&
                          numeric(fields[index + 1])));
              halfRow = half && !halfRow;
              children.add(
                SizedBox(
                  key: field.key,
                  width: half
                      ? (constraints.maxWidth - AppSpacing.md) / 2
                      : constraints.maxWidth,
                  child: field,
                ),
              );
            }
            return Wrap(
              spacing: AppSpacing.md,
              children: children,
            );
          },
        ),
      ),
    ),
  );
}
