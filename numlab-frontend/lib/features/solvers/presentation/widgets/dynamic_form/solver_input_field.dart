import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:numlab_frontend/features/solvers/domain/models/models.dart';
import 'package:numlab_frontend/features/solvers/presentation/bloc/bloc.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/dynamic_form/dynamic_boolean_field.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/dynamic_form/dynamic_matrix_field.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/dynamic_form/dynamic_point_list_field.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/dynamic_form/dynamic_select_field.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/dynamic_form/dynamic_text_field.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/dynamic_form/dynamic_vector_field.dart';

/// Selects the existing type adapter and dispatches its unchanged field event.
class SolverInputField extends StatelessWidget {
  const SolverInputField({
    required this.field,
    required this.value,
    required this.enabled,
    required this.lastInput,
    this.errorText,
    super.key,
  });
  final SolverInputFieldConfig field;
  final dynamic value;
  final String? errorText;
  final bool enabled;
  final bool lastInput;

  @override
  Widget build(BuildContext context) {
    void changed(dynamic value) => context.read<SolverFormBloc>().add(
      SolverFormFieldChanged(fieldName: field.name, value: value),
    );
    return switch (field.type) {
      SolverInputFieldType.equation ||
      SolverInputFieldType.number ||
      SolverInputFieldType.integer => DynamicTextField(
        config: field,
        value: value,
        onChanged: changed,
        errorText: errorText,
        enabled: enabled,
        lastInput: lastInput,
      ),
      SolverInputFieldType.matrix => DynamicMatrixField(
        config: field,
        value: value,
        onChanged: changed,
        errorText: errorText,
        enabled: enabled,
        lastInput: lastInput,
      ),
      SolverInputFieldType.vector => DynamicVectorField(
        config: field,
        value: value,
        onChanged: changed,
        errorText: errorText,
        enabled: enabled,
        lastInput: lastInput,
      ),
      SolverInputFieldType.pointList => DynamicPointListField(
        config: field,
        value: value,
        onChanged: changed,
        errorText: errorText,
        enabled: enabled,
        lastInput: lastInput,
      ),
      SolverInputFieldType.select => DynamicSelectField(
        config: field,
        value: value?.toString(),
        onChanged: changed,
        errorText: errorText,
        enabled: enabled,
      ),
      SolverInputFieldType.boolean => DynamicBooleanField(
        config: field,
        value: value == true,
        onChanged: changed,
        enabled: enabled,
      ),
    };
  }
}
