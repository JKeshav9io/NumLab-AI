import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:go_router/go_router.dart';
import 'package:numlab_frontend/core/error/failures.dart';
import 'package:numlab_frontend/core/router/app_router.dart';
import 'package:numlab_frontend/core/theme/theme.dart';
import 'package:numlab_frontend/features/auth/domain/entities/user.dart';
import 'package:numlab_frontend/features/auth/presentation/bloc/bloc.dart';
import 'package:numlab_frontend/features/history/domain/entities/entities.dart';
import 'package:numlab_frontend/features/history/domain/usecases/usecases.dart';
import 'package:numlab_frontend/features/history/presentation/bloc/bloc.dart';
import 'package:numlab_frontend/features/profile/domain/entities/profile_preferences.dart';
import 'package:numlab_frontend/features/profile/presentation/bloc/preferences_bloc.dart';
import 'package:numlab_frontend/features/solvers/presentation/screens/home_screen.dart';
import 'package:numlab_frontend/injection_container.dart';
import 'package:numlab_frontend/presentation/shell/app_shell.dart';
import 'package:numlab_frontend/shared/widgets/widgets.dart';

import '../../../../support/phase_six_support.dart';
import '../../../profile/presentation/bloc/preferences_bloc_test.dart';

class _Detail extends Fake implements GetHistoryRunByIdUseCase {}

const _capture = Key('stage_c_capture');
PaginatedHistory _result({String id = 'recent-one', int count = 1}) =>
    PaginatedHistory(
      runs: List.generate(
        count,
        (index) => HistoryRun(
          id: count == 1 ? id : '$id-$index',
          method: 'bisection',
          createdAt: DateTime(2026),
        ),
      ),
      pagination: Pagination(
        total: count,
        limit: 20,
        offset: 0,
        hasMore: false,
      ),
    );

void main() {
  setUpAll(() async {
    const directory =
        'D:/Tools/Flutter/flutter/bin/cache/artifacts/material_fonts';
    for (final entry in {
      'Roboto': 'roboto-regular.ttf',
      'MaterialIcons': 'materialicons-regular.otf',
    }.entries) {
      final file = File('$directory/${entry.value}');
      if (file.existsSync()) {
        await (FontLoader(
          entry.key,
        )..addFont(file.readAsBytes().then(ByteData.sublistView))).load();
      }
    }
  });
  late PhaseSixAuthSource auth;
  late PhaseSixHistoryUseCase reads;
  late List<HistoryBloc> owners;
  late PreferencesBloc prefs;
  late GoRouter router;
  setUp(() async {
    await sl.reset();
    auth = PhaseSixAuthSource(AuthAuthenticated(user: phaseSixUser));
    reads = PhaseSixHistoryUseCase()..handler = () async => Right(_result());
    owners = [];
    prefs = PreferencesBloc(repository: MemoryPreferencesRepository())
      ..add(const PreferencesRestored());
    sl
      ..registerSingleton<PreferencesBloc>(prefs)
      ..registerFactory<HistoryBloc>(() {
        final bloc = HistoryBloc(
          getHistoryRunsUseCase: reads,
          getHistoryRunByIdUseCase: _Detail(),
        );
        owners.add(bloc);
        return bloc;
      });
  });
  tearDown(() async {
    await prefs.close();
    await auth.close();
    await sl.reset();
  });

  Future<void> launch(
    WidgetTester tester, {
    bool dark = false,
    bool narrow = false,
    String location = '/',
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = narrow
        ? const Size(320, 568)
        : const Size(390, 900);
    addTearDown(tester.view.reset);
    router = GoRouter(
      initialLocation: location,
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => HomeScreen(
            showExplorer: state.uri.queryParameters['view'] == 'explore',
          ),
        ),
        GoRoute(
          path: '/workspace/:categoryId',
          builder: (context, state) =>
              Scaffold(body: Text('Workspace ${state.uri}')),
        ),
        GoRoute(
          path: '/history',
          builder: (context, state) =>
              const Scaffold(body: Text('History destination')),
        ),
        GoRoute(
          path: '/history/:id',
          builder: (context, state) => Scaffold(
            body: Text('Saved detail ${state.pathParameters['id']}'),
          ),
        ),
        GoRoute(
          path: '/history/:id/report',
          builder: (context, state) => Scaffold(
            body: Text('Saved report ${state.pathParameters['id']}'),
          ),
        ),
        GoRoute(
          path: '/profile',
          builder: (context, state) =>
              const Scaffold(body: Text('Profile destination')),
        ),
        GoRoute(
          path: '/profile/preferences',
          builder: (context, state) =>
              const Scaffold(body: Text('Preferences destination')),
        ),
      ],
    );
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      router.dispose();
    });
    await tester.pumpWidget(
      RepaintBoundary(
        key: _capture,
        child: BlocProvider<AuthBloc>.value(
          value: auth,
          child: MaterialApp.router(
            debugShowCheckedModeBanner: false,
            theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
            routerConfig: router,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(narrow ? 1.3 : 1)),
              child: Overlay.wrap(
                child: AppShell(router: router, child: child!),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  Future<void> tap(WidgetTester tester, String key) async {
    final finder = find.byKey(Key(key));
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> shot(WidgetTester tester, String name) async {
    expect(tester.takeException(), isNull);
    if (!const bool.fromEnvironment('CAPTURE_STAGE_C')) return;
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(_capture),
    );
    final shadows = debugDisableShadows;
    void repaint(RenderObject node) {
      node
        ..markNeedsPaint()
        ..visitChildren(repaint);
    }

    try {
      debugDisableShadows = false;
      repaint(boundary);
      await tester.pump();
      await tester.runAsync(() async {
        final image = await boundary.toImage();
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        final file = File('.dart_tool/home-stage-c/screenshots/$name.png');
        await file.parent.create(recursive: true);
        await file.writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
    } finally {
      debugDisableShadows = shadows;
      repaint(boundary);
      await tester.pump();
    }
  }

  for (final dark in [false, true]) {
    final mode = dark ? 'dark' : 'light';
    testWidgets('search/filter/no-results/clear/cancel $mode', (tester) async {
      await launch(tester, dark: dark);
      await tester.pumpAndSettle();
      await tap(tester, 'home_search_button');
      final field = find.byType(TextField);
      expect(tester.testTextInput.isVisible, isTrue);
      await tester.enterText(field, 'bisection');
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('discovery_method_bisection')),
        findsOneWidget,
      );
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      await shot(tester, 'search-active-$mode');
      await tap(tester, 'home_filter_algebra');
      expect(find.text('No matching solvers'), findsOneWidget);
      await shot(tester, 'no-results-$mode');
      await tester.tap(find.byTooltip('Clear search'));
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(field).controller!.text, isEmpty);
      expect(
        tester.widget<FilterChip>(find.byType(FilterChip).at(1)).selected,
        isTrue,
      );
      expect(find.text('No matching solvers'), findsNothing);
      await tap(tester, 'home_search_cancel');
      expect(find.byKey(const Key('home_search_active')), findsNothing);
      await tap(tester, 'home_search_button');
      expect(
        tester.widget<FilterChip>(find.byType(FilterChip).first).selected,
        isTrue,
      );
      expect(tester.widget<TextField>(field).controller!.text, isEmpty);
      await tester.enterText(field, 'bisection');
      await tester.pumpAndSettle();
      await tap(tester, 'discovery_method_bisection');
      expect(
        router.routeInformationProvider.value.uri.toString(),
        '/workspace/root-finding?method=bisection',
      );
    });
    for (final menu in ['profile', 'recent', 'fab']) {
      final trigger = switch (menu) {
        'profile' => 'appbar_profile_button',
        'recent' => 'home_recent_menu_recent-one',
        _ => 'home_create_button',
      };
      testWidgets('$menu menu routes, Escape, auth dismissal $mode', (
        tester,
      ) async {
        await launch(tester, dark: dark);
        await tester.pumpAndSettle();
        await tap(tester, trigger);
        expect(find.byType(PopupMenuItem<int>), findsWidgets);
        await shot(tester, '$menu-menu-$mode');
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.byType(PopupMenuItem<int>), findsNothing);
        await tap(tester, trigger);
        auth
          ..change(const AuthUnauthenticated())
          ..change(AuthAuthenticated(user: phaseSixUser));
        await tester.pumpAndSettle();
        expect(find.byType(PopupMenuItem<int>), findsNothing);
        expect(auth.events, isEmpty);
        await tap(tester, trigger);
        await tester.tapAt(const Offset(8, 200));
        await tester.pumpAndSettle();
        expect(find.byType(PopupMenuItem<int>), findsNothing);
        await tap(tester, trigger);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.byType(PopupMenuItem<int>), findsNothing);
      });
    }
    testWidgets('bottom navigation selection, reselect and FAB $mode', (
      tester,
    ) async {
      await launch(tester, dark: dark);
      await tester.pumpAndSettle();
      final nav = find.byType(NavigationBar);
      expect(tester.widget<NavigationBar>(nav).destinations, hasLength(5));
      await shot(tester, 'bottom-navigation-$mode');
      for (final entry in {
        'Explore': 1,
        'History': 3,
        'Profile': 4,
        'Home': 0,
      }.entries) {
        final target = find.descendant(of: nav, matching: find.text(entry.key));
        await tester.tap(target);
        await tester.pumpAndSettle();
        expect(tester.widget<NavigationBar>(nav).selectedIndex, entry.value);
        final before = router.routeInformationProvider.value.uri;
        final count = owners.length;
        await tester.tap(target);
        await tester.pumpAndSettle();
        expect(router.routeInformationProvider.value.uri, before);
        expect(owners.length, count);
      }
      await tap(tester, 'home_create_button');
      expect(router.routeInformationProvider.value.uri.toString(), '/');
      await tap(tester, 'create_explore');
      expect(
        router.routeInformationProvider.value.uri.toString(),
        AppRoutes.explorer,
      );
    });
    testWidgets(
      'refresh failure keeps rows, shows dismissible feedback $mode',
      (tester) async {
        await launch(tester, dark: dark);
        await tester.pumpAndSettle();
        reads.handler = () async =>
            const Left(NetworkFailure(message: 'Refresh connection failed'));
        owners.single.add(const HistoryRefreshRequested());
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('home_recent_recent-one')), findsOneWidget);
        expect(find.text('Refresh connection failed'), findsOneWidget);
        final close = find.descendant(
          of: find.byType(SnackBar),
          matching: find.byType(IconButton),
        );
        await tester.tap(close);
        await tester.pumpAndSettle();
        expect(find.text('Refresh connection failed'), findsNothing);
        expect(find.byKey(const Key('home_recent_recent-one')), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
    testWidgets('test-only four feedback styles preview $mode', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 900);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        RepaintBoundary(
          key: _capture,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
            home: Scaffold(
              body: Builder(
                builder: (context) => Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (final status in AppStatus.values)
                      appFeedbackSnackBar(
                        context,
                        status: status,
                        message: switch (status) {
                          AppStatus.success =>
                            'Calculation completed successfully.',
                          AppStatus.info => 'Generating PDF report...',
                          AppStatus.error =>
                            'Invalid input: Upper limit must be greater than lower limit.',
                          AppStatus.warning =>
                            'No convergence: increase number of iterations or try a different method.',
                        },
                      ).withAnimation(const AlwaysStoppedAnimation<double>(1)),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsNWidgets(4));
      await shot(tester, 'feedback-styles-$mode');
    });
  }

  testWidgets('loading skeleton and initial network retry recover to empty', (
    tester,
  ) async {
    final pending = Completer<Either<Failure, PaginatedHistory>>();
    reads.handler = () => pending.future;
    await launch(tester);
    expect(find.byKey(const Key('home_loading_skeleton')), findsOneWidget);
    expect(find.byKey(const Key('home_hero')), findsNothing);
    pending.complete(const Left(NetworkFailure(message: 'Device is offline')));
    await tester.pumpAndSettle();
    expect(find.text('No internet connection'), findsOneWidget);
    expect(find.text('Device is offline'), findsOneWidget);
    reads.handler = () async => Right(_result(count: 0));
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('No recent calculations'), findsOneWidget);
    expect(find.byKey(const Key('home_initial_error')), findsNothing);
  });
  testWidgets('non-network failures retain their accurate message', (
    tester,
  ) async {
    reads.handler = () async =>
        const Left(ServerFailure(message: 'History service unavailable'));
    await launch(tester);
    await tester.pumpAndSettle();
    expect(find.text('History service unavailable'), findsOneWidget);
    expect(find.text('No internet connection'), findsNothing);
    expect(find.text('Could not load recent calculations'), findsOneWidget);
  });
  testWidgets('session replacement closes popup and rejects delayed old runs', (
    tester,
  ) async {
    final pending = Completer<Either<Failure, PaginatedHistory>>();
    reads.handler = () => pending.future;
    await launch(tester);
    await tester.pumpAndSettle();
    await tap(tester, 'appbar_profile_button');
    reads.handler = () async => Right(_result(id: 'new-session'));
    auth.change(
      AuthAuthenticated(
        user: User(
          id: 'replacement',
          name: 'New User',
          email: 'new@example.com',
          emailVerified: false,
          createdAt: DateTime(2026),
        ),
      ),
    );
    await tester.pumpAndSettle();
    pending.complete(Right(_result(id: 'old-session')));
    await tester.pumpAndSettle();
    expect(find.byType(PopupMenuItem<int>), findsNothing);
    expect(find.byKey(const Key('home_recent_old-session')), findsNothing);
    expect(find.byKey(const Key('home_recent_new-session')), findsOneWidget);
    expect(owners.first.isClosed, isTrue);
  });
  testWidgets(
    'saved Theme and Settings use Preferences; Profile is real route',
    (tester) async {
      await launch(tester);
      await tester.pumpAndSettle();
      final saved = prefs.stream.firstWhere(
        (state) =>
            !state.loading && state.preferences.theme == ThemePreference.light,
      );
      prefs.add(const PreferenceThemeSelected(ThemePreference.light));
      await tester.runAsync(() => saved);
      await tester.pumpAndSettle();
      for (final action in [
        'home_profile_theme',
        'home_profile_settings',
        'home_profile_open',
      ]) {
        await tap(tester, 'appbar_profile_button');
        expect(find.text('Theme: Light'), findsOneWidget);
        expect(find.text(phaseSixUser.email), findsOneWidget);
        await tap(tester, action);
        expect(
          router.routeInformationProvider.value.uri.path,
          action == 'home_profile_open'
              ? AppRoutes.profile
              : AppRoutes.preferences,
        );
        router.go('/');
        await tester.pumpAndSettle();
      }
    },
  );
  testWidgets(
    'recent Open/View Report use saved-run routes and refresh on return',
    (tester) async {
      await launch(tester);
      await tester.pumpAndSettle();
      for (final action in ['home_recent_open', 'home_recent_report']) {
        await tap(tester, 'home_recent_menu_recent-one');
        await tap(tester, action);
        expect(
          router.routerDelegate.currentConfiguration.last.matchedLocation,
          action == 'home_recent_open'
              ? AppRoutes.historyDetail('recent-one')
              : AppRoutes.reportPreview('recent-one'),
        );
        final count = reads.limits.length;
        router.pop();
        await tester.pumpAndSettle();
        expect(reads.limits.length, count + 1);
      }
    },
  );
  testWidgets(
    'FAB Solve uses preferred method, View History uses existing route',
    (tester) async {
      await launch(tester);
      await tester.pumpAndSettle();
      final saved = prefs.stream.firstWhere(
        (state) =>
            !state.loading && state.preferences.defaultMethodId == 'bisection',
      );
      prefs.add(const PreferenceMethodSelected('bisection'));
      await tester.runAsync(() => saved);
      await tester.pumpAndSettle();
      await tap(tester, 'home_create_button');
      await tap(tester, 'create_solve');
      expect(
        router.routeInformationProvider.value.uri.toString(),
        '/workspace/root-finding?method=bisection',
      );
      await tap(tester, 'home_create_button');
      await tap(tester, 'create_history');
      expect(router.routeInformationProvider.value.uri.path, '/history');
    },
  );
  testWidgets(
    'logout reuses confirmation; replacement cannot log out a new session',
    (tester) async {
      await launch(tester);
      await tester.pumpAndSettle();
      await tap(tester, 'appbar_profile_button');
      await tap(tester, 'home_profile_logout');
      expect(find.text('Logout?'), findsOneWidget);
      await tap(tester, 'profile_logout_cancel');
      expect(auth.events, isEmpty);
      await tap(tester, 'appbar_profile_button');
      await tap(tester, 'home_profile_logout');
      auth
        ..change(const AuthUnauthenticated())
        ..change(AuthAuthenticated(user: phaseSixUser));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('profile_logout_confirm')), findsNothing);
      expect(auth.events, isEmpty);
      await tap(tester, 'appbar_profile_button');
      await tap(tester, 'home_profile_logout');
      await tap(tester, 'profile_logout_confirm');
      expect(auth.events, [const AuthLogoutRequested()]);
    },
  );
  testWidgets(
    '320px/1.3x keyboard, search Back, filters and menus remain usable',
    (tester) async {
      await launch(tester, dark: true, narrow: true);
      await tester.pumpAndSettle();
      await tap(tester, 'home_search_button');
      tester.view.viewInsets = const FakeViewPadding(bottom: 240);
      await tester.pumpAndSettle();
      expect(find.byType(NavigationBar), findsNothing);
      await tester.enterText(find.byType(TextField), 'not-a-method');
      await tester.pumpAndSettle();
      expect(find.text('No matching solvers'), findsOneWidget);
      expect(tester.takeException(), isNull);
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('home_search_active')), findsNothing);
      expect(find.byType(NavigationBar), findsOneWidget);
      await tap(tester, 'appbar_profile_button');
      expect(tester.takeException(), isNull);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await tap(tester, 'home_search_button');
      final semantics = tester.ensureSemantics();
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      semantics.dispose();
    },
  );
  testWidgets(
    'menu rejects a synchronous session change before stream delivery',
    (tester) async {
      var owner = Object();
      var calls = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AppActionMenu(
              key: const Key('snapshot_menu'),
              tooltip: 'Snapshot menu',
              sessionSnapshot: () => owner,
              actions: [
                AppMenuAction(
                  key: const Key('snapshot_action'),
                  label: 'Open',
                  icon: Icons.open_in_new,
                  onPressed: () => calls++,
                ),
              ],
            ),
          ),
        ),
      );
      await tap(tester, 'snapshot_menu');
      final popup = tester.element(find.byKey(const Key('snapshot_action')));
      Navigator.of(popup).pop(0);
      owner = Object();
      await tester.pumpAndSettle();
      expect(calls, 0);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'FAB keyboard activation restores focus; navigation dismisses its menu',
    (tester) async {
      await launch(tester);
      await tester.pumpAndSettle();
      var reached = false;
      for (var step = 0; step < 40; step++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        final context = FocusManager.instance.primaryFocus?.context;
        if (context?.findAncestorWidgetOfExactType<FloatingActionButton>() !=
            null) {
          reached = true;
          break;
        }
      }
      expect(reached, isTrue);
      final before = FocusManager.instance.primaryFocus;
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('create_solve')), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(FocusManager.instance.primaryFocus, same(before));
      await tap(tester, 'home_create_button');
      final nav = find.byType(NavigationBar);
      final readers = owners.length;
      await tester.tap(find.descendant(of: nav, matching: find.text('Home')));
      await tester.pumpAndSettle();
      expect(find.byType(PopupMenuItem<int>), findsNothing);
      expect(owners.length, readers);
      expect(router.routeInformationProvider.value.uri.toString(), '/');
      await tap(tester, 'home_create_button');
      await tester.tap(
        find.descendant(of: nav, matching: find.text('Explore')),
      );
      await tester.pumpAndSettle();
      expect(find.byType(PopupMenuItem<int>), findsNothing);
      expect(
        router.routeInformationProvider.value.uri.toString(),
        AppRoutes.explorer,
      );
    },
  );
  testWidgets(
    'dark loading, network error retry, empty and server error states',
    (tester) async {
      final pending = Completer<Either<Failure, PaginatedHistory>>();
      reads.handler = () => pending.future;
      await launch(tester, dark: true);
      expect(find.byKey(const Key('home_loading_skeleton')), findsOneWidget);
      pending.complete(
        const Left(NetworkFailure(message: 'Dark offline state')),
      );
      await tester.pumpAndSettle();
      expect(find.text('No internet connection'), findsOneWidget);
      expect(find.text('Dark offline state'), findsOneWidget);
      reads.handler = () async => Right(_result(count: 0));
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('No recent calculations'), findsOneWidget);
      reads.handler = () async =>
          const Left(ServerFailure(message: 'Dark server failure'));
      owners.single.add(const HistoryRefreshRequested());
      await tester.pumpAndSettle();
      expect(find.text('Dark server failure'), findsOneWidget);
      expect(find.text('No internet connection'), findsNothing);
    },
  );
  testWidgets(
    'auth changes clear active search, filters, owned rows and feedback',
    (tester) async {
      await launch(tester);
      await tester.pumpAndSettle();
      await tap(tester, 'home_search_button');
      await tester.enterText(find.byType(TextField), 'bisection');
      await tester.pumpAndSettle();
      await tap(tester, 'home_filter_numerical');
      reads.handler = () async =>
          const Left(NetworkFailure(message: 'Session-owned feedback'));
      owners.single.add(const HistoryRefreshRequested());
      await tester.pumpAndSettle();
      expect(find.text('Session-owned feedback'), findsOneWidget);
      auth.change(const AuthUnauthenticated());
      await tester.pumpAndSettle();
      expect(find.text('Session-owned feedback'), findsNothing);
      expect(find.byKey(const Key('home_search_active')), findsNothing);
      expect(find.byKey(const Key('home_recent_recent-one')), findsNothing);
      expect(owners.first.isClosed, isTrue);
      reads.handler = () async => Right(_result());
      auth.change(AuthAuthenticated(user: phaseSixUser));
      await tester.pumpAndSettle();
      await tap(tester, 'home_search_button');
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        isEmpty,
      );
      expect(
        tester.widget<FilterChip>(find.byType(FilterChip).first).selected,
        isTrue,
      );
    },
  );
  testWidgets('keyboard menu selection opens a real route', (tester) async {
    await launch(tester);
    await tester.pumpAndSettle();
    await tap(tester, 'home_create_button');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(
      router.routeInformationProvider.value.uri.toString(),
      AppRoutes.explorer,
    );
    expect(find.byType(PopupMenuItem<int>), findsNothing);
  });
}
