import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:numlab_frontend/core/theme/theme.dart';
import 'package:numlab_frontend/features/profile/domain/entities/profile_preferences.dart';
import 'package:numlab_frontend/features/profile/presentation/bloc/preferences_bloc.dart';
import 'package:numlab_frontend/features/profile/presentation/screens/preferences_screen.dart';
import 'package:numlab_frontend/features/solvers/domain/models/solver_method_registry.dart';

import '../bloc/preferences_bloc_test.dart';

void main() {
  for (final dark in [false, true]) {
    testWidgets(
      'preferences controls select real values and reflect committed state ($dark)',
      (tester) async {
        final repository = MemoryPreferencesRepository();
        final bloc = PreferencesBloc(repository: repository)
          ..add(const PreferencesRestored());
        addTearDown(bloc.close);
        await tester.pumpWidget(
          BlocProvider.value(
            value: bloc,
            child: MaterialApp(
              theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
              home: const PreferencesScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        for (final mode in ThemePreference.values) {
          await tester.tap(find.byKey(Key('theme_${mode.name}')));
          await tester.pumpAndSettle();
          expect(repository.value.theme, mode);
        }
        await tester.tap(find.byType(DropdownButtonFormField<String>));
        await tester.pumpAndSettle();
        await tester.tap(
          find.text(SolverMethodRegistry.getById('bisection')!.name).last,
        );
        await tester.pumpAndSettle();
        expect(repository.value.defaultMethodId, 'bisection');
        await tester.tap(find.byType(DropdownButtonFormField<String>));
        await tester.pumpAndSettle();
        await tester.tap(find.text('None').last);
        await tester.pumpAndSettle();
        expect(repository.value.defaultMethodId, isNull);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
