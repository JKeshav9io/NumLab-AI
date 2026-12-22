import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:numlab_frontend/app.dart';
import 'package:numlab_frontend/core/router/app_router.dart';
import 'package:numlab_frontend/features/auth/presentation/bloc/bloc.dart';
import 'package:numlab_frontend/features/solvers/presentation/bloc/bloc.dart';
import 'package:numlab_frontend/features/solvers/presentation/screens/solver_workspace_screen.dart';
import 'package:numlab_frontend/injection_container.dart';
import 'package:numlab_frontend/presentation/shell/app_destination.dart';

import '../../support/history_route_dependencies.dart';
import '../../support/phase_two_support.dart';

void main() {
  late ShellTestAuth auth;
  late AppRouter router;
  late ShellTestExecute execute;
  late List<SolverFormBloc> workspaces;

  Future<void> launch(
    WidgetTester tester, {
    String location = '/',
    AuthState state = const AuthUnauthenticated(),
    Size size = const Size(390, 844),
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    auth = ShellTestAuth(state);
    router = AppRouter(authBloc: auth, initialLocation: location);
    sl
      ..registerSingleton<AuthBloc>(auth)
      ..registerSingleton<AppRouter>(router)
      ..registerFactory<SolverFormBloc>(() {
        final bloc = SolverFormBloc(executeSolverUseCase: execute);
        workspaces.add(bloc);
        return bloc;
      });
    await tester.pumpWidget(const NumLabApp());
    await tester.pumpAndSettle();
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      router.dispose();
      for (final bloc in workspaces) {
        if (!bloc.isClosed) await tester.runAsync(bloc.close);
      }
      await auth.close();
    });
  }

  Future<void> select(WidgetTester tester, String label) async {
    final nav = find.byType(NavigationBar);
    await tester.tap(find.descendant(of: nav, matching: find.text(label)));
    await tester.pumpAndSettle();
  }

  void selected(WidgetTester tester, AppDestination destination) {
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      destination.index < 2 ? destination.index : destination.index + 1,
    );
  }

  Uri getUri() => router.router.routeInformationProvider.value.uri;

  setUp(() async {
    await sl.reset();
    registerHistoryRouteDependencies();
    execute = ShellTestExecute();
    workspaces = [];
  });
  tearDown(() async => sl.reset());

  test('destination resolution maps existing children to their parent', () {
    final cases = <String, AppDestination?>{
      '/': AppDestination.home,
      '/?view=explore': AppDestination.explore,
      '/?view=unknown': AppDestination.home,
      '/workspace/root-finding?method=bisection': AppDestination.explore,
      '/solver/bisection': AppDestination.explore,
      '/history': AppDestination.history,
      '/history/id': AppDestination.history,
      '/history/id/report': AppDestination.history,
      '/profile': AppDestination.profile,
      '/login?from=/history': null,
      '/register': null,
      '/history-other': null,
    };
    for (final entry in cases.entries) {
      expect(
        AppDestination.fromUri(Uri.parse(entry.key)),
        entry.value,
        reason: entry.key,
      );
    }
  });

  testWidgets('all primary destinations navigate using the existing routes', (
    tester,
  ) async {
    await launch(tester, state: AuthAuthenticated(user: shellTestUser));
    selected(tester, AppDestination.home);
    await select(tester, 'Explore');
    expect(getUri().toString(), AppRoutes.explorer);
    selected(tester, AppDestination.explore);
    await select(tester, 'History');
    expect(getUri().path, AppRoutes.history);
    selected(tester, AppDestination.history);
    await select(tester, 'Profile');
    expect(getUri().path, AppRoutes.profile);
    selected(tester, AppDestination.profile);
    await select(tester, 'Home');
    expect(getUri().path, '/');
    expect(getUri().query, isEmpty);
    selected(tester, AppDestination.home);
    expect(auth.events, isEmpty);
    expect(execute.calls, 0);
  });

  for (final destination in [
    AppDestination.profile,
    AppDestination.history,
    AppDestination.explore,
  ]) {
    testWidgets(
      'system back from ${destination.label} reveals the same Home page',
      (tester) async {
        await launch(tester, state: AuthAuthenticated(user: shellTestUser));
        final home = tester.element(find.byKey(const Key('home_screen')));
        await select(tester, destination.label);
        await select(tester, destination.label);
        expect(router.router.canPop(), isTrue);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        selected(tester, AppDestination.home);
        expect(
          tester.element(find.byKey(const Key('home_screen'))),
          same(home),
        );
        expect(await router.router.routerDelegate.popRoute(), isFalse);
      },
    );
  }

  for (final destination in [AppDestination.history, AppDestination.profile]) {
    testWidgets(
      'guest ${destination.label} preserves login destination and restores access',
      (tester) async {
        await launch(tester);
        await select(tester, destination.label);
        expect(getUri().path, '/login');
        expect(getUri().queryParameters['from'], destination.location);
        expect(find.byType(NavigationBar), findsNothing);
        auth.change(AuthAuthenticated(user: shellTestUser));
        await tester.pumpAndSettle();
        expect(getUri().path, destination.location);
        selected(tester, destination);
        auth.change(const AuthUnauthenticated());
        await tester.pumpAndSettle();
        expect(getUri().path, '/login');
        expect(getUri().queryParameters['from'], destination.location);
      },
    );
  }

  testWidgets(
    'Home discovery, search and a method open the existing workspace deep link',
    (tester) async {
      await launch(tester);
      await tester.tap(find.byKey(const Key('home_explore_button')));
      await tester.pumpAndSettle();
      selected(tester, AppDestination.explore);
      await tester.enterText(find.byType(TextField), 'bisection');
      await tester.pumpAndSettle();
      final method = find.byKey(const Key('discovery_method_bisection'));
      await tester.ensureVisible(method);
      await tester.tap(method);
      await tester.pumpAndSettle();
      expect(
        getUri().toString(),
        AppRoutes.workspace('root-finding', 'bisection'),
      );
      expect(workspaces.single.state.config!.id, 'bisection');
      selected(tester, AppDestination.explore);
      await tester.tap(find.byKey(const Key('workspace_back_button')));
      await tester.pumpAndSettle();
      expect(getUri().path, '/');
      selected(tester, AppDestination.home);
      expect(execute.calls, 0);
    },
  );

  testWidgets(
    'workspace state survives reselect, keyboard, breakpoints and parent rebuilds',
    (tester) async {
      await launch(tester, location: '/solver/bisection');
      expect(
        getUri().toString(),
        AppRoutes.workspace('root-finding', 'bisection'),
      );
      final bloc = workspaces.single;
      final screen = tester.state(find.byType(SolverWorkspaceScreen));
      bloc.add(
        const SolverFormFieldChanged(fieldName: 'equation', value: 'x^3-7'),
      );
      await tester.pumpAndSettle();
      bloc.add(
        const SolverFormFieldsBulkChanged({
          'lowerBound': 1.0,
          'upperBound': 2.0,
        }),
      );
      await tester.pumpAndSettle();
      bloc.add(const SolverFormSubmitted());
      await tester.pumpAndSettle();
      final result = bloc.state.result;
      expect(result, isNotNull);
      expect(execute.calls, 1);
      await select(tester, 'Explore');
      expect(workspaces, [bloc]);
      expect(bloc.state.values['equation'], 'x^3-7');
      tester.view.viewInsets = const FakeViewPadding(bottom: 280);
      await tester.pumpAndSettle();
      expect(find.byType(NavigationBar), findsNothing);
      expect(
        identical(tester.state(find.byType(SolverWorkspaceScreen)), screen),
        isTrue,
      );
      tester.view.viewInsets = FakeViewPadding.zero;
      tester.view.physicalSize = const Size(1280, 900);
      await tester.pumpAndSettle();
      expect(find.byType(NavigationRail), findsOneWidget);
      expect(
        tester
            .widget<NavigationRail>(find.byType(NavigationRail))
            .selectedIndex,
        AppDestination.explore.index,
      );
      expect(
        identical(tester.state(find.byType(SolverWorkspaceScreen)), screen),
        isTrue,
      );
      // Rebuilding MaterialApp and switching auth presentation cannot recreate the route.
      auth.change(AuthAuthenticated(user: shellTestUser));
      await tester.pumpWidget(const NumLabApp());
      await tester.pumpAndSettle();
      expect(
        BlocProvider.of<SolverFormBloc>(
          tester.element(find.byType(SolverWorkspaceScreen)),
        ),
        same(bloc),
      );
      expect(workspaces, [bloc]);
      expect(bloc.state.values['equation'], 'x^3-7');
      expect(bloc.isClosed, isFalse);
      expect(bloc.state.result, same(result));
      expect(execute.calls, 1);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('solver_form_screen')), findsOneWidget);
      expect(bloc.state.result, same(result));
      expect(bloc.state.values['equation'], 'x^3-7');
      expect(execute.calls, 1);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(getUri().path, AppRoutes.home);
      expect(bloc.isClosed, isTrue);
      router.router.go(AppRoutes.workspace('root-finding', 'bisection'));
      await tester.pumpAndSettle();
      expect(workspaces.length, 2);
      expect(workspaces.last, isNot(same(bloc)));
      expect(workspaces.last.state.values['equation'], isNot('x^3-7'));
    },
  );

  testWidgets(
    'nested report and History back keep History selected; Profile back returns Home',
    (tester) async {
      const runId = '550e8400-e29b-41d4-a716-446655440000';
      await launch(
        tester,
        location: AppRoutes.reportPreview(runId),
        state: AuthAuthenticated(user: shellTestUser),
      );
      selected(tester, AppDestination.history);
      expect(find.byKey(const Key('report_preview_screen')), findsOneWidget);
      expect(router.router.canPop(), isTrue);
      await select(tester, 'History');
      expect(getUri().path, AppRoutes.reportPreview(runId));
      await tester.tap(find.byKey(const Key('report_preview_back')));
      await tester.pumpAndSettle();
      expect(getUri().path, AppRoutes.historyDetail(runId));
      selected(tester, AppDestination.history);
      await tester.tap(find.byKey(const Key('history_detail_back_button')));
      await tester.pumpAndSettle();
      expect(getUri().path, AppRoutes.history);
      await select(tester, 'Profile');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(getUri().path, '/');
      selected(tester, AppDestination.home);
    },
  );

  testWidgets('modal routes dismiss before the selected destination', (
    tester,
  ) async {
    await launch(tester, state: AuthAuthenticated(user: shellTestUser));
    await select(tester, 'Profile');
    final context = tester.element(find.byKey(const Key('profile_screen')));
    for (final dialog in [true, false]) {
      final closed = dialog
          ? showDialog<void>(
              context: context,
              builder: (_) => const AlertDialog(title: Text('Overlay')),
            )
          : showModalBottomSheet<void>(
              context: context,
              builder: (_) => const Text('Overlay'),
            );
      await tester.pumpAndSettle();
      expect(find.text('Overlay'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await closed;
      expect(find.text('Overlay'), findsNothing);
      selected(tester, AppDestination.profile);
    }
  });

  testWidgets('Back closes the Home popup before delegating at the root', (
    tester,
  ) async {
    await launch(tester, state: AuthAuthenticated(user: shellTestUser));
    await tester.tap(find.byKey(const Key('appbar_profile_button')));
    await tester.pumpAndSettle();
    final profileAction = find.byKey(const Key('home_profile_open'));
    expect(profileAction, findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(profileAction, findsNothing);
    selected(tester, AppDestination.home);
    expect(await router.router.routerDelegate.popRoute(), isFalse);
  });

  testWidgets('Back restores the scroll position of the covered Home page', (
    tester,
  ) async {
    await launch(
      tester,
      state: AuthAuthenticated(user: shellTestUser),
      size: const Size(390, 450),
    );
    final scrollable = find.descendant(
      of: find.byKey(const Key('home_scroll_view')),
      matching: find.byType(Scrollable),
    );
    await tester.drag(scrollable, const Offset(0, -220));
    await tester.pumpAndSettle();
    final position = tester.state<ScrollableState>(scrollable).position;
    final offset = position.pixels;
    expect(offset, greaterThan(0));

    await select(tester, 'Profile');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    selected(tester, AppDestination.home);
    expect(tester.state<ScrollableState>(scrollable).position, same(position));
    expect(position.pixels, offset);
  });

  testWidgets('workspace navigation and form render across viewport widths', (
    tester,
  ) async {
    await launch(
      tester,
      location: AppRoutes.workspace('root-finding', 'bisection'),
    );
    for (final size in const [
      Size(360, 800),
      Size(390, 844),
      Size(768, 1024),
      Size(1024, 768),
      Size(1440, 900),
      Size(1920, 1080),
      Size(844, 390),
    ]) {
      tester.view.physicalSize = size;
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('solver_form_screen')), findsOneWidget);
      expect(tester.takeException(), isNull, reason: size.toString());
    }
    expect(workspaces, hasLength(1));
  });

  testWidgets(
    'restoration settles without a premature protected-route redirect',
    (tester) async {
      await launch(tester, location: '/history', state: const AuthInitial());
      expect(getUri().path, '/history');
      auth.change(const AuthLoading());
      await tester.pump();
      expect(getUri().path, '/history');
      auth.change(AuthAuthenticated(user: shellTestUser));
      await tester.pumpAndSettle();
      selected(tester, AppDestination.history);
      expect(getUri().path, '/history');
      expect(auth.events, isEmpty);
    },
  );

  testWidgets(
    'large-text navigation retains semantics, focus and reduced motion',
    (tester) async {
      final semantics = tester.ensureSemantics();
      tester.platformDispatcher.textScaleFactorTestValue = 3;
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      await launch(tester, size: const Size(320, 568));
      final bar = tester.widget<NavigationBar>(find.byType(NavigationBar));
      expect(bar.animationDuration, Duration.zero);
      expect(bar.labelBehavior, isNull); // The theme controls label visibility.
      expect(find.bySemanticsLabel(RegExp('Home')), findsWidgets);
      expect(find.byTooltip('Explore'), findsOneWidget);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      tester.view.physicalSize = const Size(1024, 600);
      await tester.pumpAndSettle();
      expect(
        tester.widget<NavigationRail>(find.byType(NavigationRail)).labelType,
        NavigationRailLabelType.none,
      );
      expect(tester.takeException(), isNull);
      semantics.dispose();
    },
  );

  testWidgets('rail has working tooltips and destination actions', (
    tester,
  ) async {
    await launch(tester, size: const Size(1280, 900));
    await tester.longPress(find.byTooltip('Explore'));
    await tester.pumpAndSettle();
    expect(find.text('Explore'), findsWidgets);
    await tester.tap(find.byTooltip('Explore').first);
    await tester.pumpAndSettle();
    expect(getUri().toString(), AppRoutes.explorer);
    expect(tester.takeException(), isNull);
  });

  testWidgets('keyboard traversal can focus and activate primary navigation', (
    tester,
  ) async {
    await launch(
      tester,
      location: AppRoutes.explorer,
      size: const Size(1280, 900),
    );
    var reachedRail = false;
    // Traverse the search, filters and registry rows before the shell controls.
    for (var index = 0; index < 60; index++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      final context = FocusManager.instance.primaryFocus?.context;
      if (context?.findAncestorWidgetOfExactType<NavigationRail>() != null) {
        reachedRail = true;
        break;
      }
    }
    expect(reachedRail, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(getUri().toString(), AppRoutes.home);
    expect(tester.takeException(), isNull);
  });
}
