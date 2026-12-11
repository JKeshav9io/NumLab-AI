import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:numlab_frontend/core/error/failures.dart';
import 'package:numlab_frontend/core/theme/theme.dart';
import 'package:numlab_frontend/features/explanations/domain/entities/ai_explanation_result.dart';
import 'package:numlab_frontend/features/explanations/domain/repositories/explanation_repository.dart';
import 'package:numlab_frontend/features/explanations/domain/usecases/explain_use_case.dart';
import 'package:numlab_frontend/features/explanations/presentation/bloc/bloc.dart';
import 'package:numlab_frontend/features/solvers/domain/entities/solver_result.dart';
import 'package:numlab_frontend/features/solvers/domain/models/models.dart';
import 'package:numlab_frontend/features/solvers/presentation/bloc/bloc.dart';
import 'package:numlab_frontend/features/solvers/presentation/screens/solver_workspace_screen.dart';

import 'solver_input_fixtures.dart';
import 'solver_ui_support.dart';

class WorkspaceExplanationRepository implements ExplanationRepository {
  final requests = <({SolverResult result, String? focus, bool? graph})>[];
  final pending = <Completer<Either<Failure, AiExplanationResult>>>[];
  @override
  Future<Either<Failure, AiExplanationResult>> explain({
    required SolverResult solverResult,
    String? focus,
    bool? includeGraphSummary,
  }) {
    requests.add((
      result: solverResult,
      focus: focus,
      graph: includeGraphSummary,
    ));
    final completer = Completer<Either<Failure, AiExplanationResult>>();
    pending.add(completer);
    return completer.future;
  }
}

class WorkspaceHarness {
  WorkspaceHarness({this.result = workspaceResult}) {
    solverRepository.response = () async => Right(result);
    form = solverUiBloc(solverRepository);
    explanation = ExplanationBloc(explainUseCase: ExplainUseCase(aiRepository));
  }
  final SolverResult result;
  final solverRepository = RecordingSolverRepository();
  final aiRepository = WorkspaceExplanationRepository();
  late final SolverFormBloc form;
  late final ExplanationBloc explanation;

  Future<void> mount(
    WidgetTester tester, {
    bool dark = false,
    double scale = 1,
    double keyboard = 0,
    String methodId = 'bisection',
  }) async {
    final method = SolverMethodRegistry.getById(methodId)!;
    await tester.pumpWidget(
      MaterialApp(
        theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
        home: MediaQuery(
          data: MediaQueryData(
            textScaler: TextScaler.linear(scale),
            viewInsets: EdgeInsets.only(bottom: keyboard),
            disableAnimations: true,
          ),
          child: MultiBlocProvider(
            providers: [
              BlocProvider.value(value: form),
              BlocProvider.value(value: explanation),
            ],
            child: SolverWorkspaceScreen(
              categoryId: method.category.id,
              initialMethodId: method.id,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> solve(WidgetTester tester) async {
    form.add(
      SolverFormFieldsBulkChanged(solverInputFixture(form.state.config!)),
    );
    await tester.pumpAndSettle();
    form.add(const SolverFormSubmitted());
    await tester.pumpAndSettle();
    expect(identical(form.state.result, result), isTrue);
  }

  Future<void> dispose(WidgetTester tester) async {
    for (final pending in aiRepository.pending.where((p) => !p.isCompleted)) {
      pending.complete(const Left(NetworkFailure(message: 'Test disposed')));
    }
    await tester.pumpWidget(const SizedBox.shrink());
    await form.close();
    await explanation.close();
  }
}

Future<void> selectWorkspaceView(WidgetTester tester, String label) async {
  final tab = find.descendant(
    of: find.byKey(const Key('workspace_tabs')),
    matching: find.text(label),
  );
  await tester.ensureVisible(tab);
  await tester.pump();
  await tester.tap(tab);
  // Loading requests deliberately remain pending, so avoid pumpAndSettle here.
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 250));
}

const workspaceResult = SolverResult(
  method: 'Bisection Method',
  status: 'converged',
  finalAnswer: {'root': 1.4142135623730951, 'converged': true},
  graphData: [
    {'x': 0, 'y': -2},
    {'x': 1, 'y': -1},
    {'x': 2, 'y': 2},
  ],
);
