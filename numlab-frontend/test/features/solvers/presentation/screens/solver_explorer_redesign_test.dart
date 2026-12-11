import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:numlab_frontend/app.dart';
import 'package:numlab_frontend/core/router/app_router.dart';
import 'package:numlab_frontend/features/auth/presentation/bloc/bloc.dart';
import 'package:numlab_frontend/features/solvers/domain/models/models.dart';
import 'package:numlab_frontend/features/solvers/presentation/bloc/bloc.dart';
import 'package:numlab_frontend/features/solvers/presentation/bloc/solver_discovery_bloc.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/discovery/solver_explorer_view.dart';
import 'package:numlab_frontend/injection_container.dart';

import '../../../../support/phase_two_support.dart';
import '../../../../support/solver_ui_support.dart';

class _Harness {
  final auth = ShellTestAuth(const AuthUnauthenticated());
  final repository = RecordingSolverRepository();
  final forms = <SolverFormBloc>[];
  late final router = AppRouter(
    authBloc: auth,
    initialLocation: AppRoutes.explorer,
  );

  Future<void> mount(
    WidgetTester tester, {
    bool dark = false,
    double scale = 1,
    Size size = const Size(390, 844),
  }) async {
    await sl.reset();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    tester.platformDispatcher.platformBrightnessTestValue = dark
        ? Brightness.dark
        : Brightness.light;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(() {
      tester.view.reset();
      tester.platformDispatcher.clearAllTestValues();
    });
    sl
      ..registerSingleton<AuthBloc>(auth)
      ..registerSingleton<AppRouter>(router)
      ..registerFactory<SolverFormBloc>(() {
        final bloc = solverUiBloc(repository);
        forms.add(bloc);
        return bloc;
      });
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      router.dispose();
      for (final bloc in forms) {
        if (!bloc.isClosed) await tester.runAsync(bloc.close);
      }
      await auth.close();
      await sl.reset();
    });
    await tester.pumpWidget(const NumLabApp());
    await tester.pumpAndSettle();
  }

  Future<void> filter(WidgetTester tester, SolverCategory category) async {
    final chip = find.widgetWithText(FilterChip, category.displayName);
    await tester.ensureVisible(chip);
    await tester.tap(chip);
    await tester.pumpAndSettle();
    final discovery = tester
        .element(find.byType(SolverExplorerView))
        .read<SolverDiscoveryBloc>();
    expect(discovery.state.category, category);
    expect(
      discovery.state.methods.length,
      SolverMethodRegistry.getByCategory(category).length,
    );
  }
}

Future<void> _revealMethod(WidgetTester tester, String id) async {
  await tester.scrollUntilVisible(
    find.byKey(Key('discovery_method_$id')),
    300,
    scrollable: find
        .descendant(
          of: find.byKey(const Key('solver_explorer')),
          matching: find.byType(Scrollable),
        )
        .first,
  );
  await tester.pumpAndSettle();
}

void main() {
  for (final method in SolverMethodRegistry.all) {
    testWidgets(
      'category discovery opens ${method.id} with its correct input contract',
      (tester) async {
        final app = _Harness();
        await app.mount(tester);
        await app.filter(tester, method.category);
        await _revealMethod(tester, method.id);
        await tester.tap(find.byKey(Key('discovery_method_${method.id}')));
        await tester.pumpAndSettle();
        expect(
          app.router.router.routeInformationProvider.value.uri.toString(),
          AppRoutes.workspace(method.category.id, method.id),
        );
        expect(app.forms, hasLength(1));
        expect(app.forms.single.state.config, same(method));
        expect(app.forms.single.state.values, method.defaultPayload());
        expect(
          tester
              .widget<NavigationBar>(find.byType(NavigationBar))
              .selectedIndex,
          1,
        );
        expect(app.repository.requests, isEmpty);
        expect(tester.takeException(), isNull);
      },
    );
  }

  for (final dark in [false, true]) {
    testWidgets(
      'all six sections render in ${dark ? 'dark' : 'light'} mode with actual counts',
      (tester) async {
        final app = _Harness();
        await app.mount(tester, dark: dark);
        expect(
          Theme.of(tester.element(find.byType(SolverExplorerView))).brightness,
          dark ? Brightness.dark : Brightness.light,
        );
        for (final category in SolverCategory.values) {
          await tester.scrollUntilVisible(
            find.byKey(Key('discovery_category_${category.id}')),
            500,
            scrollable: find
                .descendant(
                  of: find.byKey(const Key('solver_explorer')),
                  matching: find.byType(Scrollable),
                )
                .first,
          );
          expect(
            find.byKey(Key('discovery_category_${category.id}')),
            findsOneWidget,
          );
        }
        expect(app.repository.requests, isEmpty);
        expect(app.forms, isEmpty);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'wide discovery pairs method cards, large text stacks them without overflow',
    (tester) async {
      final app = _Harness();
      await app.mount(tester, size: const Size(1280, 900));
      final first = tester.getRect(
        find.byKey(const Key('discovery_method_bisection')),
      );
      final second = tester.getRect(
        find.byKey(const Key('discovery_method_newton-raphson')),
      );
      expect(second.left, greaterThan(first.right));
      expect(second.top, first.top);
      tester.platformDispatcher.textScaleFactorTestValue = 3;
      await tester.pumpAndSettle();
      await _revealMethod(tester, 'bisection');
      expect(
        tester
            .getSize(find.byKey(const Key('discovery_method_bisection')))
            .width,
        greaterThan(first.width),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'category route changes keep the form BLoC and replace the cached category safely',
    (tester) async {
      final app = _Harness();
      await app.mount(tester);
      app.router.router.go(AppRoutes.workspace('root-finding', 'bisection'));
      await tester.pumpAndSettle();
      final bloc = app.forms.single
        ..add(
          const SolverFormFieldChanged(fieldName: 'equation', value: 'x^3'),
        );
      await tester.pumpAndSettle();
      app.router.router.go(
        AppRoutes.workspace('integration', 'gauss-legendre'),
      );
      await tester.pumpAndSettle();
      expect(app.forms, [bloc]);
      expect(bloc.state.config!.id, 'gauss-legendre');
      expect(bloc.state.values['equation'], 'x^3');
      expect(bloc.state.values.containsKey('tolerance'), isFalse);
      expect(
        find.text('Active Method: Gauss-Legendre Quadrature'),
        findsOneWidget,
      );
      final selector = tester.widget<DropdownButton<String>>(
        find.byKey(const Key('method_selector_dropdown')),
      );
      expect(selector.value, 'gauss-legendre');
      expect(selector.items!.map((item) => item.value), [
        'trapezoidal',
        'simpson-13',
        'simpson-38',
        'gauss-legendre',
      ]);
      app.router.router.go(
        AppRoutes.workspace('interpolation', 'gauss-legendre'),
      );
      await tester.pumpAndSettle();
      expect(
        bloc.state.config!.id,
        'lagrange',
      ); // Same initial invalid-method fallback.
      expect(bloc.state.values.containsKey('equation'), isFalse);
      expect(app.repository.requests, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );

  for (final method in [
    'bisection',
    'jacobi',
    'central-difference',
    'rk4',
    'gauss-legendre',
    'function-finite-difference',
  ]) {
    testWidgets(
      '$method workspace supports 320px, 3x text and keyboard insets',
      (tester) async {
        final app = _Harness();
        await app.mount(
          tester,
          dark: true,
          scale: 3,
          size: const Size(320, 568),
        );
        final config = SolverMethodRegistry.getById(method)!;
        app.router.router.go(AppRoutes.workspace(config.category.id, method));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        tester.view.viewInsets = const FakeViewPadding(bottom: 240);
        await tester.pumpAndSettle();
        expect(find.byType(NavigationBar), findsNothing);
        await tester.ensureVisible(
          find.byKey(const Key('solver_submit_button')),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(app.forms, hasLength(1));
        expect(app.repository.requests, isEmpty);
      },
    );
  }
}
