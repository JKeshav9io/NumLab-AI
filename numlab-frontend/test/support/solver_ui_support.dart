import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:numlab_frontend/core/error/failures.dart';
import 'package:numlab_frontend/core/theme/app_theme.dart';
import 'package:numlab_frontend/features/solvers/domain/entities/solver_result.dart';
import 'package:numlab_frontend/features/solvers/domain/models/models.dart';
import 'package:numlab_frontend/features/solvers/domain/repositories/solver_repository.dart';
import 'package:numlab_frontend/features/solvers/domain/usecases/execute_solver_use_case.dart';
import 'package:numlab_frontend/features/solvers/presentation/bloc/bloc.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/dynamic_form/dynamic_solver_form.dart';

class RecordingSolverRepository implements SolverRepository {
  final requests =
      <
        ({
          SolverMethodConfig config,
          Map<String, dynamic> payload,
          String? token,
        })
      >[];
  Future<Either<Failure, SolverResult>> Function()? response;

  @override
  Future<Either<Failure, SolverResult>> solve({
    required SolverMethodConfig config,
    required Map<String, dynamic> payload,
    String? accessToken,
  }) async {
    requests.add((
      config: config,
      payload: Map.of(payload),
      token: accessToken,
    ));
    return response?.call() ??
        Right(SolverResult(method: config.id, finalAnswer: const {'value': 2}));
  }
}

SolverFormBloc solverUiBloc(RecordingSolverRepository repository) =>
    SolverFormBloc(
      executeSolverUseCase: ExecuteSolverUseCase(repository),
    );

Future<void> mountSolverForm(
  WidgetTester tester,
  SolverFormBloc bloc, {
  bool dark = false,
  double scale = 1,
  double keyboard = 0,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
      home: MediaQuery(
        data: MediaQueryData(
          textScaler: TextScaler.linear(scale),
          viewInsets: EdgeInsets.only(bottom: keyboard),
          disableAnimations: true,
        ),
        child: BlocProvider.value(
          value: bloc,
          child: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: BlocBuilder<SolverFormBloc, SolverFormState>(
                builder: (context, state) => state.config == null
                    ? const SizedBox.shrink()
                    : DynamicSolverForm(config: state.config!, state: state),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Finder solverField(String name) => find.byKey(Key('field_$name'));

TextEditingController solverController(WidgetTester tester, String name) =>
    tester
        .widget<EditableText>(
          find.descendant(
            of: solverField(name),
            matching: find.byType(EditableText),
          ),
        )
        .controller;

Future<void> enterSolverValue(
  WidgetTester tester,
  String name,
  String text,
) async {
  await tester.ensureVisible(solverField(name));
  await tester.enterText(solverField(name), text);
  await tester.pumpAndSettle();
}
