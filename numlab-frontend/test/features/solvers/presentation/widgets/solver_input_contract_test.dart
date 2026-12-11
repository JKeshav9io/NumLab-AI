import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:numlab_frontend/features/solvers/domain/models/models.dart';
import 'package:numlab_frontend/features/solvers/presentation/bloc/bloc.dart';

import '../../../../support/solver_input_fixtures.dart';
import '../../../../support/solver_ui_support.dart';

void main() {
  for (final dark in [false, true]) {
    for (final method in SolverMethodRegistry.all) {
      testWidgets(
        '${method.id} ${dark ? 'dark' : 'light'} input, validation, payload and omission',
        (tester) async {
          final repository = RecordingSolverRepository();
          final bloc = solverUiBloc(repository)
            ..add(SolverFormLoadStarted(solverId: method.id));
          try {
            await mountSolverForm(tester, bloc, dark: dark);
            expect(
              Theme.of(
                tester.element(find.byKey(const Key('dynamic_solver_form'))),
              ).brightness,
              dark ? Brightness.dark : Brightness.light,
            );
            for (final field in method.fields) {
              expect(
                solverField(field.name),
                findsOneWidget,
                reason: '${method.id}: ${field.name}',
              );
            }
            expect(bloc.state.values, method.defaultPayload());
            final submit = find.byKey(const Key('solver_submit_button'));
            await tester.ensureVisible(submit);
            await tester.tap(submit);
            await tester.pumpAndSettle();
            expect(repository.requests, isEmpty);
            for (final field in method.fields.where(
              (field) =>
                  field.validation.isRequired && field.defaultValue == null,
            )) {
              expect(
                bloc.state.fieldErrors[field.name],
                isNotNull,
                reason: '${method.id}: ${field.name}',
              );
            }
            final fixture = solverInputFixture(method);
            for (final entry in fixture.entries) {
              final field = method.getField(entry.key)!;
              await enterSolverValue(
                tester,
                entry.key,
                solverInputText(field, entry.value),
              );
            }
            expect(bloc.state.fieldErrors, isEmpty);
            await tester.ensureVisible(submit);
            await tester.tap(submit);
            await tester.pumpAndSettle();
            expect(repository.requests, hasLength(1));
            expect(repository.requests.single.config, same(method));
            final expected = {...method.defaultPayload(), ...fixture};
            expect(repository.requests.single.payload, expected);
            expect(bloc.state.hasResult, isTrue);
            expect(find.byKey(const Key('solver_result_card')), findsOneWidget);

            final optional = method.fields.where(
              (field) =>
                  !field.validation.isRequired &&
                  field.type != SolverInputFieldType.boolean &&
                  field.name != 'steps' &&
                  field.name != 'xn',
            );
            if (optional.isNotEmpty) {
              for (final field in optional) {
                await enterSolverValue(tester, field.name, '');
                expected.remove(field.name);
                expect(solverController(tester, field.name).text, isEmpty);
              }
              await tester.ensureVisible(submit);
              await tester.tap(submit);
              await tester.pumpAndSettle();
              expect(repository.requests, hasLength(2));
              expect(repository.requests.last.payload, expected);
              expect(bloc.state.hasResult, isTrue);
            }
            expect(tester.takeException(), isNull);
          } finally {
            await tester.pumpWidget(const SizedBox.shrink());
            await tester.pump();
            await tester.runAsync(bloc.close);
          }
        },
      );
    }
  }
}
