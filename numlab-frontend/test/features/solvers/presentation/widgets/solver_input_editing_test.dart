import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:numlab_frontend/core/error/failures.dart';
import 'package:numlab_frontend/features/solvers/domain/entities/solver_result.dart';
import 'package:numlab_frontend/features/solvers/presentation/bloc/bloc.dart';

import '../../../../support/solver_ui_support.dart';

void main() {
  late RecordingSolverRepository repository;
  late SolverFormBloc bloc;

  setUp(() {
    repository = RecordingSolverRepository();
  });
  tearDown(() => bloc.close());

  Future<void> launch(WidgetTester tester, String method) async {
    bloc = solverUiBloc(repository)
      ..add(SolverFormLoadStarted(solverId: method));
    await mountSolverForm(tester, bloc);
  }

  testWidgets(
    'matrix brackets and vector separators preserve structured values and raw edits',
    (tester) async {
      await launch(tester, 'jacobi');
      await enterSolverValue(tester, 'matrix', '[[4, 1], [1, 3]]');
      expect(bloc.state.values['matrix'], [
        [4, 1],
        [1, 3],
      ]);
      expect(solverController(tester, 'matrix').text, '[[4, 1], [1, 3]]');
      await enterSolverValue(tester, 'constants', '[9, 7]');
      expect(bloc.state.values['constants'], [9, 7]);
      expect(solverController(tester, 'constants').text, '[9, 7]');
      await enterSolverValue(tester, 'constants', '9,');
      expect(solverController(tester, 'constants').text, '9,');
      await enterSolverValue(tester, 'constants', '9, -');
      expect(bloc.state.values['constants'], '9, -');
      expect(bloc.state.fieldErrors['constants'], isNotNull);
    },
  );

  testWidgets(
    'reset restores numeric defaults when the parsed value is unchanged',
    (tester) async {
      await launch(tester, 'bisection');
      await enterSolverValue(tester, 'tolerance', '0.00010');
      expect(solverController(tester, 'tolerance').text, '0.00010');
      final controller = solverController(tester, 'tolerance');
      await tester.ensureVisible(find.byKey(const Key('solver_reset_button')));
      await tester.tap(find.byKey(const Key('solver_reset_button')));
      await tester.pumpAndSettle();
      await tester.pump();
      expect(solverController(tester, 'tolerance').text, '0.0001');
      expect(bloc.state.touchedFields, isEmpty);
      expect(() => controller.addListener(() {}), throwsFlutterError);
    },
  );

  testWidgets(
    'compatible methods retain controller, raw text and optional omission',
    (tester) async {
      await launch(tester, 'bisection');
      await enterSolverValue(tester, 'equation', 'Sin(x) - x');
      await enterSolverValue(tester, 'tolerance', '1e-6');
      final controller = solverController(tester, 'tolerance');
      bloc.add(const SolverFormMethodSwitched(solverId: 'newton-raphson'));
      await tester.pumpAndSettle();
      await tester.pump();
      expect(solverController(tester, 'tolerance'), same(controller));
      expect(controller.text, '1e-6');
      expect(bloc.state.values['equation'], 'Sin(x) - x');
      expect(bloc.state.values.containsKey('lowerBound'), isFalse);
      await tester.pump();
      expect(solverController(tester, 'initialGuess').text, isEmpty);
      await enterSolverValue(tester, 'tolerance', '');
      bloc.add(const SolverFormMethodSwitched(solverId: 'secant'));
      await tester.pumpAndSettle();
      expect(bloc.state.values['tolerance'], isNull);
      expect(solverController(tester, 'tolerance').text, isEmpty);
    },
  );

  testWidgets(
    'incompatible same-name inputs dispose their controller and focus',
    (tester) async {
      await launch(tester, 'jacobi');
      await enterSolverValue(tester, 'initialGuess', '1, 2');
      final old = tester.widget<EditableText>(
        find.descendant(
          of: solverField('initialGuess'),
          matching: find.byType(EditableText),
        ),
      );
      bloc.add(const SolverFormMethodSwitched(solverId: 'newton-raphson'));
      await tester.pumpAndSettle();
      await tester.pump();
      expect(solverController(tester, 'initialGuess').text, isEmpty);
      expect(bloc.state.values.containsKey('initialGuess'), isFalse);
      expect(() => old.controller.addListener(() {}), throwsFlutterError);
      expect(() => old.focusNode.addListener(() {}), throwsFlutterError);
    },
  );

  testWidgets(
    'theme, scaling, keyboard and columns preserve editing resources',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1100, 900);
      addTearDown(tester.view.reset);
      await launch(tester, 'bisection');
      await enterSolverValue(tester, 'lowerBound', '1.234567890123456789');
      final controller = solverController(tester, 'lowerBound')
        ..selection = const TextSelection.collapsed(offset: 5);
      tester.view.physicalSize = const Size(320, 568);
      await mountSolverForm(tester, bloc, dark: true, scale: 3, keyboard: 240);
      expect(solverController(tester, 'lowerBound'), same(controller));
      expect(controller.text, '1.234567890123456789');
      expect(controller.selection.baseOffset, 5);
      await tester.ensureVisible(find.byKey(const Key('solver_submit_button')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Next moves focus and Done hides input without submitting', (
    tester,
  ) async {
    await launch(tester, 'bisection');
    await enterSolverValue(tester, 'equation', 'x^2-2');
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pumpAndSettle();
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'lowerBound');
    await enterSolverValue(tester, 'maxIterations', '100');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(tester.testTextInput.isVisible, isFalse);
    expect(repository.requests, isEmpty);
  });

  testWidgets(
    'in-flight solve disables editing, reset and duplicate submissions',
    (tester) async {
      await launch(tester, 'bisection');
      await enterSolverValue(tester, 'equation', 'x^2-2');
      await enterSolverValue(tester, 'lowerBound', '1');
      await enterSolverValue(tester, 'upperBound', '2');
      final pending = Completer<Either<Failure, SolverResult>>();
      repository.response = () => pending.future;
      final submit = find.byKey(const Key('solver_submit_button'));
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();
      await tester.pump();
      expect(repository.requests, hasLength(1));
      for (final field in tester.widgetList<TextField>(
        find.byType(TextField),
      )) {
        expect(field.enabled, isFalse);
      }
      expect(
        tester
            .widget<SwitchListTile>(solverField('includeExplanation'))
            .onChanged,
        isNull,
      );
      expect(
        tester
            .widget<FilledButton>(
              find.descendant(of: submit, matching: find.byType(FilledButton)),
            )
            .onPressed,
        isNull,
      );
      pending.complete(
        const Right(
          SolverResult(method: 'bisection', finalAnswer: {'root': 2}),
        ),
      );
      await tester.pumpAndSettle();
      expect(bloc.state.hasResult, isTrue);
      await tester.pump();
      expect(repository.requests, hasLength(1));
    },
  );

  testWidgets(
    'numeric editing preserves decimal separator, exponent and caret',
    (tester) async {
      await launch(tester, 'bisection');
      await enterSolverValue(tester, 'lowerBound', '1.');
      expect(solverController(tester, 'lowerBound').text, '1.');
      await enterSolverValue(tester, 'lowerBound', '1e-');
      expect(bloc.state.values['lowerBound'], '1e-');
      await enterSolverValue(tester, 'lowerBound', '1e-12');
      final controller = solverController(tester, 'lowerBound');
      expect(controller.text, '1e-12');
      controller.selection = const TextSelection.collapsed(offset: 2);
      bloc.add(const SolverFormValidateRequested());
      await tester.pumpAndSettle();
      expect(controller.selection.baseOffset, 2);
      expect(repository.requests, isEmpty);
    },
  );

  testWidgets('clearing a changed optional default stays blank and null', (
    tester,
  ) async {
    await launch(tester, 'bisection');
    await enterSolverValue(tester, 'tolerance', '0.01');
    await enterSolverValue(tester, 'tolerance', '');
    expect(bloc.state.values['tolerance'], isNull);
    expect(solverController(tester, 'tolerance').text, isEmpty);
  });

  testWidgets(
    'matrix editing preserves raw row separators and incomplete cells',
    (tester) async {
      await launch(tester, 'gauss-elimination');
      await enterSolverValue(tester, 'matrix', '2 1; 1 3');
      expect(bloc.state.values['matrix'], [
        [2, 1],
        [1, 3],
      ]);
      expect(solverController(tester, 'matrix').text, '2 1; 1 3');
      await enterSolverValue(tester, 'matrix', '2 1; 1 -');
      expect(bloc.state.values['matrix'], '2 1; 1 -');
      expect(solverController(tester, 'matrix').text, '2 1; 1 -');
    },
  );

  testWidgets(
    'point rows with extra coordinates remain invalid instead of dropping data',
    (tester) async {
      await launch(tester, 'lagrange');
      await enterSolverValue(tester, 'points', '0, 1, 99\n1, 2');
      expect(bloc.state.values['points'], '0, 1, 99\n1, 2');
      expect(bloc.state.fieldErrors['points'], isNotNull);
      expect(repository.requests, isEmpty);
    },
  );
}
