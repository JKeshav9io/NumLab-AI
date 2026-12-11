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

import '../../../../support/phase_six_support.dart';
import '../../../profile/presentation/bloc/preferences_bloc_test.dart';

class _Detail extends Fake implements GetHistoryRunByIdUseCase {}

PaginatedHistory result([int count = 7]) => PaginatedHistory(
  runs: List.generate(
    count,
    (i) => HistoryRun(
      id: 'run-$i',
      method: 'bisection',
      createdAt: DateTime(2026),
    ),
  ),
  pagination: Pagination(total: count, limit: 20, offset: 0, hasMore: false),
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
  setUp(() async {
    await sl.reset();
    auth = PhaseSixAuthSource(AuthAuthenticated(user: phaseSixUser));
    reads = PhaseSixHistoryUseCase()..handler = () async => Right(result());
    owners = [];
    sl.registerFactory<HistoryBloc>(() {
      final bloc = HistoryBloc(
        getHistoryRunsUseCase: reads,
        getHistoryRunByIdUseCase: _Detail(),
      );
      owners.add(bloc);
      return bloc;
    });
  });
  tearDown(() async {
    await auth.close();
    await sl.reset();
  });

  Future<void> launch(WidgetTester tester) async {
    await tester.pumpWidget(phaseSixHarness(const HomeScreen(), auth));
    await tester.pump();
    await tester.pump();
  }

  testWidgets('real recent history displays five registry method names', (
    tester,
  ) async {
    await launch(tester);
    await tester.pumpAndSettle();
    expect(reads.limits, [20]);
    expect(find.text('Bisection Method'), findsNWidgets(5));
    expect(find.byKey(const Key('home_recent_run-5')), findsNothing);
    expect(find.text('See All'), findsOneWidget);
    expect(find.text('student@example.com'), findsNothing);
    expect(auth.events, isEmpty);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    expect(owners.single.isClosed, isTrue);
  });

  testWidgets('guest never creates a history reader', (tester) async {
    auth.change(const AuthUnauthenticated());
    await launch(tester);
    expect(owners, isEmpty);
    expect(reads.limits, isEmpty);
    expect(find.byKey(const Key('home_login_button')), findsOneWidget);
  });

  testWidgets('logout and same-user re-login discard a pending response', (
    tester,
  ) async {
    final pending = Completer<Either<Failure, PaginatedHistory>>();
    reads.handler = () => pending.future;
    await launch(tester);
    final old = owners.single;
    auth.change(const AuthUnauthenticated());
    reads.handler = () async => Right(result(0));
    auth.change(AuthAuthenticated(user: phaseSixUser));
    await tester.pump();
    await tester.pump();
    pending.complete(Right(result()));
    await tester.pumpAndSettle();
    expect(old.isClosed, isTrue);
    expect(owners, hasLength(2));
    expect(find.text('No recent calculations'), findsOneWidget);
    expect(find.byKey(const Key('home_recent_run-0')), findsNothing);
  });

  testWidgets(
    'account replacement closes old reader, name update retains reader',
    (tester) async {
      await launch(tester);
      final old = owners.single;
      auth.change(
        AuthAuthenticated(
          user: User(
            id: 'other',
            name: 'Saved Name',
            email: 'other@example.com',
            emailVerified: false,
            createdAt: DateTime(2026),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(old.isClosed, isTrue);
      expect(owners, hasLength(2));
      expect(find.text('Hi Saved Name,'), findsOneWidget);
      auth.change(
        AuthAuthenticated(
          user: User(
            id: 'other',
            name: 'Edited Name',
            email: 'other@example.com',
            emailVerified: false,
            createdAt: DateTime(2026),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(owners, hasLength(2));
      expect(find.text('Hi Edited Name,'), findsOneWidget);
    },
  );

  testWidgets('network error retry loads real empty state', (tester) async {
    reads.handler = () async =>
        const Left(NetworkFailure(message: 'Connection unavailable'));
    await launch(tester);
    await tester.pumpAndSettle();
    expect(find.text('Connection unavailable'), findsOneWidget);
    reads.handler = () async => Right(result(0));
    await tester.ensureVisible(find.text('Retry'));
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(reads.limits, hasLength(2));
    expect(find.text('No recent calculations'), findsOneWidget);
  });

  testWidgets('resume refresh retains real rows when refresh fails', (
    tester,
  ) async {
    await launch(tester);
    await tester.pumpAndSettle();
    reads.handler = () async => const Left(NetworkFailure(message: 'Offline'));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('Offline'), findsOneWidget);
    expect(find.byKey(const Key('home_recent_run-0')), findsOneWidget);
  });
  for (final action in [
    'home_explore_button',
    'home_solve_button',
    'home_history_button',
    'appbar_profile_button',
    'See All',
  ]) {
    testWidgets('$action reaches its working route', (tester) async {
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) =>
                state.uri.queryParameters['view'] == 'explore'
                ? const Scaffold(body: Text('Explorer destination'))
                : const HomeScreen(),
          ),
          GoRoute(
            path: '/history',
            builder: (context, state) =>
                const Scaffold(body: Text('History destination')),
          ),
          GoRoute(
            path: '/profile',
            builder: (context, state) =>
                const Scaffold(body: Text('Profile destination')),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        BlocProvider<AuthBloc>.value(
          value: auth,
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
      final finder = action == 'See All'
          ? find.text(action)
          : find.byKey(Key(action));
      await tester.ensureVisible(finder);
      await tester.tap(finder);
      await tester.pumpAndSettle();
      if (action == 'appbar_profile_button') {
        await tester.tap(find.byKey(const Key('home_profile_open')));
        await tester.pumpAndSettle();
      }
      final destination = action == 'appbar_profile_button'
          ? '/profile'
          : action == 'See All' || action == 'home_history_button'
          ? '/history'
          : '/?view=explore';
      expect(router.routeInformationProvider.value.uri.toString(), destination);
    });
  }

  testWidgets('Solve Problem honors saved default method', (tester) async {
    final repository = MemoryPreferencesRepository()
      ..value = const ProfilePreferences(defaultMethodId: 'bisection');
    final prefs = PreferencesBloc(repository: repository)
      ..add(const PreferencesRestored());
    sl.registerSingleton<PreferencesBloc>(prefs);
    addTearDown(prefs.close);
    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (context, state) => const HomeScreen()),
        GoRoute(
          path: '/workspace/:category',
          builder: (context, state) =>
              const Scaffold(body: Text('Workspace destination')),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      BlocProvider<AuthBloc>.value(
        value: auth,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('home_solve_button')));
    await tester.pumpAndSettle();
    expect(
      router.routeInformationProvider.value.uri.toString(),
      '/workspace/root-finding?method=bisection',
    );
  });

  for (final dark in [false, true]) {
    for (final narrow in [false, true]) {
      testWidgets('Home preview dark=$dark narrow=$narrow', (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = narrow
            ? const Size(320, 568)
            : const Size(390, 900);
        addTearDown(tester.view.reset);
        const capture = Key('home_capture');
        await tester.pumpWidget(
          RepaintBoundary(
            key: capture,
            child: BlocProvider<AuthBloc>.value(
              value: auth,
              child: MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
                home: MediaQuery(
                  data: MediaQueryData(
                    textScaler: TextScaler.linear(narrow ? 1.3 : 1),
                  ),
                  child: const HomeScreen(),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        if (const bool.fromEnvironment('CAPTURE_HOME')) {
          final boundary = tester.renderObject<RenderRepaintBoundary>(
            find.byKey(capture),
          );
          await tester.runAsync(() async {
            final image = await boundary.toImage();
            final bytes = await image.toByteData(
              format: ui.ImageByteFormat.png,
            );
            final file = File(
              '.dart_tool/home-stage-b/screenshots/home-${dark ? 'dark' : 'light'}-${narrow ? '320-1.3x' : '390'}.png',
            );
            await file.parent.create(recursive: true);
            await file.writeAsBytes(bytes!.buffer.asUint8List());
            image.dispose();
          });
        }
      });
    }
  }
  testWidgets(
    'Explorer retains its authenticated Profile shortcut without Home history',
    (tester) async {
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) => const HomeScreen(showExplorer: true),
          ),
          GoRoute(
            path: '/profile',
            builder: (context, state) =>
                const Scaffold(body: Text('Profile destination')),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        BlocProvider<AuthBloc>.value(
          value: auth,
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
      expect(owners, isEmpty);
      await tester.tap(find.byKey(const Key('appbar_profile_button')));
      await tester.pumpAndSettle();
      expect(router.routeInformationProvider.value.uri.path, '/profile');
    },
  );
}
