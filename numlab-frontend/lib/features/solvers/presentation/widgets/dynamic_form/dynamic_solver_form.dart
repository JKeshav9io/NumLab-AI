import 'package:flutter/material.dart';
import 'package:numlab_frontend/core/theme/theme.dart';
import 'package:numlab_frontend/features/solvers/domain/models/models.dart';
import 'package:numlab_frontend/features/solvers/presentation/bloc/bloc.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/dynamic_form/solver_field_section.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/dynamic_form/solver_form_actions.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/dynamic_form/solver_input_field.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/result/solver_result_view.dart';
import 'package:numlab_frontend/shared/widgets/widgets.dart';

/// Presentation of the existing schema, values, errors and submission events.
class DynamicSolverForm extends StatefulWidget {
  const DynamicSolverForm({
    required this.config,
    required this.state,
    this.showInlineResult = true,
    super.key,
  });
  final SolverMethodConfig config;
  final SolverFormState state;

  /// The workspace hosts results separately; standalone forms retain the legacy view.
  final bool showInlineResult;

  @override
  State<DynamicSolverForm> createState() => _DynamicSolverFormState();
}

class _DynamicSolverFormState extends State<DynamicSolverForm> {
  int _resetRevision = 0;

  @override
  void didUpdateWidget(DynamicSolverForm oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Reset also replaces raw edits that parse to the same numeric default.
    if (oldWidget.state.touchedFields.isNotEmpty &&
        widget.state.touchedFields.isEmpty &&
        oldWidget.config.id == widget.config.id) {
      _resetRevision++;
    }
  }

  String? _errorFor(SolverInputFieldConfig field) {
    final own = widget.state.getFieldError(field.name);
    if (own != null) return own;
    for (final rule in widget.config.crossFieldRules) {
      if (rule.affectedFieldNames.contains(field.name)) {
        final error = widget.state.fieldErrors[rule.id];
        if (error != null) return error;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final config = widget.config;
    final state = widget.state;
    final definition = <SolverInputFieldConfig>[];
    final parameters = <SolverInputFieldConfig>[];
    final optional = <SolverInputFieldConfig>[];
    final output = <SolverInputFieldConfig>[];
    for (final field in config.fields) {
      if (field.type == SolverInputFieldType.boolean) {
        output.add(field);
      } else if (field.name == 'xn' || field.name == 'steps') {
        // Optional individually, required as an either/or specification by ODE.
        parameters.add(field);
      } else if (!field.validation.isRequired) {
        optional.add(field);
      } else if (field.type == SolverInputFieldType.equation ||
          field.type == SolverInputFieldType.matrix ||
          field.type == SolverInputFieldType.vector ||
          field.type == SolverInputFieldType.pointList) {
        definition.add(field);
      } else {
        parameters.add(field);
      }
    }
    final groups = [definition, parameters, optional, output];
    final textFields = groups
        .expand((fields) => fields)
        .where(
          (field) =>
              field.type != SolverInputFieldType.boolean &&
              field.type != SolverInputFieldType.select,
        )
        .toList();
    final crossErrors = state.fieldErrors.entries
        .where((entry) => config.getField(entry.key) == null)
        .toList();

    Widget section(
      String title,
      List<SolverInputFieldConfig> fields, {
      bool columns = false,
      String? description,
    }) => SolverFieldSection(
      key: ValueKey(title),
      title: title,
      description: description,
      columns: columns,
      fields: [
        for (final field in fields)
          SolverInputField(
            key: ValueKey((field.name, field.type, _resetRevision)),
            field: field,
            enabled: !state.isSubmitting,
            value: state.getValue(field.name),
            errorText: _errorFor(field),
            lastInput:
                textFields.isNotEmpty && textFields.last.name == field.name,
          ),
      ],
    );

    return FocusTraversalGroup(
      child: Column(
        key: const Key('dynamic_solver_form'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (crossErrors.isNotEmpty)
            Column(
              key: const Key('cross_field_error_banner'),
              children: [
                for (final error in crossErrors)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.md),
                    child: AppNotice(
                      key: Key('cross_field_error_${error.key}'),
                      status: AppStatus.error,
                      title: 'Validation Errors',
                      message: '\u2022 ${error.value}',
                    ),
                  ),
              ],
            ),
          if (definition.isNotEmpty)
            section(
              'Problem inputs',
              definition,
              description: 'Fields marked * are required.',
            ),
          if (parameters.isNotEmpty)
            section('Parameters', parameters, columns: true),
          if (optional.isNotEmpty)
            section(
              'Additional options',
              optional,
              columns: true,
              description:
                  'Optional. Leave blank to omit a parameter; Reset restores configured defaults.',
            ),
          if (output.isNotEmpty) section('Output options', output),
          SolverFormActions(submitting: state.isSubmitting),
          if (state.isFailure &&
              state.errorMessage != null &&
              crossErrors.isEmpty &&
              state.fieldErrors.isEmpty)
            Padding(
              key: const Key('solver_execution_error_banner'),
              padding: const EdgeInsets.only(top: AppSpacing.md),
              child: AppNotice(
                key: const Key('solver_execution_error'),
                status: AppStatus.error,
                message: state.errorMessage!,
              ),
            ),
          if (widget.showInlineResult && state.hasResult)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.lg),
              child: SolverResultView(result: state.result!),
            ),
        ],
      ),
    );
  }
}
