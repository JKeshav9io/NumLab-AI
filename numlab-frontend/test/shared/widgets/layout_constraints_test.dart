import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:numlab_frontend/core/theme/app_theme.dart';
import 'package:numlab_frontend/features/auth/presentation/bloc/bloc.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/discovery/home_dashboard.dart';
import 'package:numlab_frontend/shared/widgets/layout/app_section.dart';

import '../../support/phase_two_support.dart';

void main() {
  testWidgets('dashboard survives zero width and keyboard resize transitions', (
    tester,
  ) async {
    final auth = ShellTestAuth(const AuthUnauthenticated());
    addTearDown(auth.close);
    for (final width in [0.0, 16.0, 32.0, 320.0, 800.0]) {
      await tester.pumpWidget(
        BlocProvider<AuthBloc>.value(
          value: auth,
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(800, 600),
                viewInsets: EdgeInsets.only(bottom: 240),
              ),
              child: Scaffold(
                body: Align(
                  alignment: Alignment.topLeft,
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    child: SizedBox(
                      key: ValueKey(width),
                      width: width,
                      child: const HomeDashboard(),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull, reason: 'width $width');
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'settled width $width');
    }
    expect(find.text('Solve • Learn • Visualize'), findsOneWidget);
  });

  testWidgets('dashboard bounds an unbounded Row width to the viewport', (
    tester,
  ) async {
    final auth = ShellTestAuth(const AuthUnauthenticated());
    addTearDown(auth.close);
    await tester.pumpWidget(
      BlocProvider<AuthBloc>.value(
        value: auth,
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const Scaffold(body: Row(children: [HomeDashboard()])),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Solve • Learn • Visualize'), findsOneWidget);
  });

  testWidgets(
    'section stacks its header under unbounded scroll/Row constraints',
    (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: const Scaffold(
            body: SingleChildScrollView(
              child: Row(
                children: [
                  AppSection(
                    title: 'Section',
                    trailing: Text('All'),
                    child: SizedBox(width: 80, height: 20),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.text('All'), findsOneWidget);
    },
  );
}
