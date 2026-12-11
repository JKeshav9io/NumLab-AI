import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:numlab_frontend/features/solvers/presentation/bloc/bloc.dart';

import '../../../../support/solver_input_fixtures.dart';
import '../../../../support/solver_ui_support.dart';

void main() {
  void scenario(
    String name,
    String id,
    Future<void> Function(
      WidgetTester,
      SolverFormBloc,
      RecordingSolverRepository,
    )
    body,
  ) {
    testWidgets(name, (tester) async {
      final repository = RecordingSolverRepository();
      final bloc = solverUiBloc(repository)
        ..add(SolverFormLoadStarted(solverId: id));
      try {
        await mountSolverForm(tester, bloc);
        for (final entry in solverInputFixture(bloc.state.config!).entries) {
          await enterSolverValue(
            tester,
            entry.key,
            solverInputText(
              bloc.state.config!.getField(entry.key)!,
              entry.value,
            ),
          );
        }
        await body(tester, bloc, repository);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        await tester.runAsync(bloc.close);
      }
    });
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> submit(WidgetTester tester) =>
      tap(tester, find.byKey(const Key('solver_submit_button')));

  for (final id in ['simpson-13', 'simpson-38']) {
    scenario(
      '$id retains invalid subintervals and shows its configured inline constraint',
      id,
      (tester, bloc, repository) async {
        await enterSolverValue(
          tester,
          'subintervals',
          id == 'simpson-13' ? '7' : '4',
        );
        final expected = bloc.state.fieldErrors['subintervals'];
        expect(expected, isNotNull);
        final field = tester.widget<TextField>(
          find.descendant(
            of: solverField('subintervals'),
            matching: find.byType(TextField),
          ),
        );
        expect(field.decoration!.errorText, expected);
        await submit(tester);
        expect(repository.requests, isEmpty);
        expect(
          solverController(tester, 'subintervals').text,
          id == 'simpson-13' ? '7' : '4',
        );
        await enterSolverValue(tester, 'subintervals', '6');
        await submit(tester);
        expect(repository.requests.single.payload['subintervals'], 6);
        expect(bloc.state.hasResult, isTrue);
      },
    );
  }

  scenario(
    'Gauss-Legendre keeps all quadrature choices and existing select wire values',
    'gauss-legendre',
    (tester, bloc, repository) async {
      expect(bloc.state.values['points'], 3);
      for (final points in [2, 3, 4, 5]) {
        await tap(tester, solverField('points'));
        await tester.tap(find.text('$points Points').last);
        await tester.pumpAndSettle();
        await submit(tester);
        expect(repository.requests.last.payload['points'], '$points');
        expect(
          repository.requests.last.payload.keys,
          isNot(contains('subintervals')),
        );
        expect(
          repository.requests.last.payload.keys,
          isNot(contains('tolerance')),
        );
        expect(
          repository.requests.last.payload.keys,
          isNot(contains('maxIterations')),
        );
      }
      expect(repository.requests, hasLength(4));
    },
  );

  scenario(
    'zero exact value, explicit false output flags and expression normalization are preserved',
    'trapezoidal',
    (tester, bloc, repository) async {
      await enterSolverValue(tester, 'equation', 'Sin(x)');
      await enterSolverValue(tester, 'exactValue', '0');
      await tap(tester, solverField('includeExplanation'));
      await tap(tester, solverField('includeGraphData'));
      await submit(tester);
      expect(repository.requests.single.payload, {
        'equation': 'sin(x)',
        'lowerBound': 0,
        'upperBound': 1,
        'subintervals': 6,
        'exactValue': 0,
        'includeExplanation': false,
        'includeGraphData': false,
      });
      expect(solverController(tester, 'equation').text, 'Sin(x)');
    },
  );

  for (final id in ['euler', 'heun', 'rk4', 'milne']) {
    scenario(
      '$id retains either target x or step-count serialization and error mapping',
      id,
      (tester, bloc, repository) async {
        await enterSolverValue(tester, 'steps', '');
        await enterSolverValue(tester, 'xn', '0.4');
        await submit(tester);
        expect(repository.requests.single.payload['xn'], 0.4);
        expect(
          repository.requests.single.payload.containsKey('steps'),
          isFalse,
        );
        await enterSolverValue(tester, 'steps', '4');
        await submit(tester);
        expect(repository.requests, hasLength(1));
        expect(
          bloc.state.fieldErrors['ode.stepSpecification'],
          'provide either xn or steps, not both',
        );
        for (final name in ['xn', 'steps']) {
          final input = tester.widget<TextField>(
            find.descendant(
              of: solverField(name),
              matching: find.byType(TextField),
            ),
          );
          expect(
            input.decoration!.errorText,
            'provide either xn or steps, not both',
          );
        }
        await enterSolverValue(tester, 'xn', '');
        await submit(tester);
        expect(repository.requests, hasLength(2));
        expect(repository.requests.last.payload['steps'], 4);
        expect(repository.requests.last.payload.containsKey('xn'), isFalse);
      },
    );
  }

  for (final dark in [false, true]) {
    testWidgets(
      'input labels and touch targets remain accessible (${dark ? 'dark' : 'light'})',
      (tester) async {
        final semantics = tester.ensureSemantics();
        final bloc = solverUiBloc(RecordingSolverRepository())
          ..add(const SolverFormLoadStarted(solverId: 'bisection'));
        try {
          await mountSolverForm(tester, bloc, dark: dark);
          expect(find.bySemanticsLabel(RegExp('Equation f')), findsWidgets);
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          await tester.ensureVisible(
            find.byKey(const Key('solver_submit_button')),
          );
          await tester.pumpAndSettle();
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        } finally {
          semantics.dispose();
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump();
          await tester.runAsync(bloc.close);
        }
      },
    );
  }
}
