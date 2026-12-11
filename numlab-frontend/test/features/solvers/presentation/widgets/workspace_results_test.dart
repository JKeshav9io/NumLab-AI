import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:numlab_frontend/core/theme/theme.dart';
import 'package:numlab_frontend/features/solvers/domain/entities/solver_explanation.dart';
import 'package:numlab_frontend/features/solvers/domain/entities/solver_result.dart';
import 'package:numlab_frontend/features/solvers/presentation/bloc/workspace_view_bloc.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/result/result_value_view.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/result/solver_final_answer_view.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/result/solver_iteration_panel.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/result/solver_results_panel.dart';

void main() {
  Future<void> mount(
    WidgetTester tester,
    SolverResult result, {
    bool dark = false,
    double scale = 1,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
        home: MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(scale)),
          child: BlocProvider(
            create: (_) => WorkspaceViewBloc(),
            child: Scaffold(
              body: SingleChildScrollView(
                child: SolverResultsPanel(result: result),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  const shapes = <String, Map<String, dynamic>>{
    'root finding': {'root': 1.2345678901234567, 'converged': true},
    'linear systems': {
      'solution': [1, 2, 3],
      'matrix': [
        [1, 0],
        [0, 1],
      ],
    },
    'interpolation': {
      'predictedY': 2.875,
      'coefficients': [1, 2, 3],
    },
    'ODE': {
      'points': [
        {'x': 0, 'y': 1, 'stepError': 0.0001},
      ],
      'lastY': 1.2,
    },
    'integration': {'integral': 0.7468241328, 'trueError': 2.1e-8},
    'differentiation': {
      'derivative': 4,
      'details': {
        'stencil': [-1, 0, 1],
        'order': 2,
      },
    },
  };
  for (final dark in [false, true]) {
    for (final shape in shapes.entries) {
      testWidgets(
        '${shape.key} complete answer in ${dark ? 'dark' : 'light'}',
        (tester) async {
          await mount(
            tester,
            SolverResult(method: shape.key, finalAnswer: shape.value),
            dark: dark,
          );
          for (final entry in shape.value.entries) {
            expect(
              find.byKey(Key('workspace_answer_${entry.key}')),
              findsOneWidget,
            );
            final value = find
                .descendant(
                  of: find.byKey(Key('workspace_answer_${entry.key}')),
                  matching: find.byType(ResultValueView),
                )
                .first;
            expect(tester.widget<ResultValueView>(value).value, entry.value);
            if (entry.value is num) {
              expect(
                find.text(SolverFinalAnswerView.formatValue(entry.value)),
                findsWidgets,
              );
            }
          }
          final expectedStatus = shape.value['converged'] == true
              ? 'Converged'
              : 'Result available';
          expect(find.text(expectedStatus), findsWidgets);
          expect(find.textContaining('Estimated Error'), findsNothing);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  for (final status in [
    'converged',
    'failed',
    'diverged',
    'max_iterations_reached',
    'not_converged',
    'custom_status',
  ]) {
    testWidgets(
      'explicit numerical status $status, warnings and flag retained',
      (tester) async {
        await mount(
          tester,
          SolverResult(
            method: 'Method',
            status: status,
            finalAnswer: const {'root': 2, 'converged': false},
            warnings: const ['Approximate result only.'],
          ),
        );
        final label = switch (status) {
          'converged' => 'Converged',
          'failed' || 'diverged' => 'Failed',
          'max_iterations_reached' || 'not_converged' => 'Not converged',
          _ => 'Custom status',
        };
        expect(find.text(label), findsWidgets);
        expect(find.text('False'), findsOneWidget);
        expect(find.text('Approximate result only.'), findsOneWidget);
        expect(find.textContaining('accuracy'), findsNothing);
      },
    );
  }

  testWidgets(
    'deterministic explanation, inputs and long metadata remain selectable',
    (tester) async {
      final request = 'request-${List.filled(50, '0123456789').join()}';
      await mount(
        tester,
        SolverResult(
          method: 'Method',
          finalAnswer: const {'value': 2},
          input: const {'n': 6},
          requestId: request,
          timestamp: '2026-11-02T10:00:00Z',
          explanation: const SolverExplanation(
            summary: '**Computed** by the solver.',
            steps: ['Use the supplied interval.', 'Return the approximation.'],
          ),
        ),
      );
      expect(find.text('Computed by the solver.'), findsOneWidget);
      expect(find.text('Return the approximation.'), findsOneWidget);
      expect(find.text('Request: $request'), findsNothing);
      expect(find.byType(SelectionArea), findsWidgets);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('large mixed iteration rows are lazy and all reachable', (
    tester,
  ) async {
    final rows = <dynamic>[
      {
        'x': 1,
        'nested': {
          'vector': [1, 2],
        },
      },
      null,
      [2, 3],
      ...List.generate(
        997,
        (index) => {'x': index + 3, 'value': 'row-${index + 3}'},
      ),
    ];
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: Scaffold(
          body: SingleChildScrollView(
            child: SolverIterationPanel(iterations: rows),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('workspace_iteration_0')), findsOneWidget);
    expect(find.byKey(const Key('workspace_iteration_999')), findsNothing);
    expect(find.byType(ResultValueView).evaluate().length, lessThan(60));
    final list = find.byKey(const PageStorageKey('workspace_iteration_rows'));
    await tester.scrollUntilVisible(
      list,
      500,
      scrollable: find.byType(Scrollable).first,
    );
    final scrollable = find.byType(Scrollable).last;
    final state = tester.state<ScrollableState>(scrollable);
    expect(state.position.maxScrollExtent, greaterThan(0));
    state.position.jumpTo(state.position.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  for (final dark in [false, true]) {
    testWidgets(
      '320px, 3x text, long numbers and wide matrix ${dark ? 'dark' : 'light'}',
      (tester) async {
        tester.view.physicalSize = const Size(320, 568);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await mount(
          tester,
          SolverResult(
            method: 'A very long numerical method name',
            finalAnswer: {
              'solution': [List.filled(16, 1.2345678901234567)],
              'value': '1234567890123456789012345678901234567890',
            },
            warnings: const ['This calculation did not converge.'],
          ),
          dark: dark,
          scale: 3,
        );
        expect(tester.takeException(), isNull);
        await tester.drag(
          find.byType(SingleChildScrollView).first,
          const Offset(0, -3000),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );
  }

  test(
    'point map metadata and nested values are never discarded by formatting',
    () {
      expect(
        SolverFinalAnswerView.formatValue([
          {'x': 1, 'y': 2, 'error': 0.001},
        ]),
        'X: 1, Y: 2, Error: 0.001',
      );
      expect(
        SolverFinalAnswerView.formatValue([
          {'x': 1, 'y': 2},
        ]),
        '(1, 2)',
      );
      expect(SolverFinalAnswerView.formatValue(double.nan), 'NaN');
      expect(SolverFinalAnswerView.formatValue(double.infinity), 'Infinity');
    },
  );
}
