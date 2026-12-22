import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:numlab_frontend/core/theme/app_theme.dart';
import 'package:numlab_frontend/features/auth/presentation/bloc/bloc.dart';
import 'package:numlab_frontend/features/solvers/presentation/screens/home_screen.dart';

import '../../../../support/phase_two_support.dart';

void main() {
  late ShellTestAuth auth;

  Future<void> launch(
    WidgetTester tester, {
    bool dark = false,
    double scale = 1,
    bool explore = false,
    double keyboard = 0,
  }) async {
    await tester.pumpWidget(
      BlocProvider<AuthBloc>.value(
        value: auth,
        child: MaterialApp(
          theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
          home: MediaQuery(
            data: MediaQueryData(
              textScaler: TextScaler.linear(scale),
              viewInsets: EdgeInsets.only(bottom: keyboard),
              disableAnimations: true,
            ),
            child: HomeScreen(showExplorer: explore),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  setUp(() => auth = ShellTestAuth(const AuthUnauthenticated()));
  tearDown(() => auth.close());

  for (final dark in [false, true]) {
    for (final width in [320.0, 390.0, 800.0, 1200.0]) {
      for (final scale in [1.0, 1.3, 3.0]) {
        testWidgets('Home width=$width scale=$scale dark=$dark', (
          tester,
        ) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = Size(width, 900);
          addTearDown(tester.view.reset);
          await launch(tester, dark: dark, scale: scale);
          expect(find.text('Solve • Learn • Visualize'), findsOneWidget);
          for (final key in [
            'home_search_button',
            'home_solve_button',
            'home_explore_button',
            'home_history_button',
            'home_login_button',
          ]) {
            final action = find.byKey(Key(key));
            await tester.ensureVisible(action);
            await tester.pumpAndSettle();
            final rect = tester.getRect(action);
            expect(rect.left, greaterThanOrEqualTo(0));
            expect(rect.right, lessThanOrEqualTo(width));
            expect(tester.takeException(), isNull);
          }
          expect(auth.events, isEmpty);
        });
      }
    }
  }

  testWidgets('Explorer filters actual methods and resets an empty result', (
    tester,
  ) async {
    await launch(tester, explore: true);
    final field = find.byType(TextField);
    await tester.enterText(field, 'no-such-method');
    await tester.pumpAndSettle();
    expect(find.text('0 methods'), findsOneWidget);
    expect(find.text('No matching solvers'), findsOneWidget);
    await tester.ensureVisible(find.text('Clear search and filters'));
    await tester.tap(find.text('Clear search and filters'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(field).controller!.text, isEmpty);
    expect(find.text('27 methods'), findsOneWidget);
    await tester.enterText(field, 'newton');
    // A second edit before the first event has rendered must not clear typing.
    await tester.enterText(field, '');
    await tester.enterText(field, 'bisection');
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(field).controller!.text, 'bisection');
    expect(find.text('1 method'), findsOneWidget);
    expect(find.byKey(const Key('discovery_method_bisection')), findsOneWidget);
    await tester.tap(find.byTooltip('Clear search'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(field).controller!.text, isEmpty);
    expect(find.text('27 methods'), findsOneWidget);
  });

  testWidgets('Explorer supports large text and keyboard on a narrow screen', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 568);
    addTearDown(tester.view.reset);
    await launch(tester, explore: true, scale: 3, keyboard: 240);
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.byType(TextField));
    await tester.enterText(find.byType(TextField), 'bisection');
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const Key('discovery_method_bisection')),
      200,
      scrollable: find
          .descendant(
            of: find.byKey(const Key('solver_explorer')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('Home actions have accessible labels and Android touch targets', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await launch(tester);
    expect(find.bySemanticsLabel('Explore Solvers'), findsWidgets);
    expect(
      tester.getSize(find.byKey(const Key('home_explore_button'))).height,
      greaterThanOrEqualTo(48),
    );
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    semantics.dispose();
  });
}
