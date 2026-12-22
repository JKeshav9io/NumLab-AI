import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:numlab_frontend/features/auth/domain/entities/user.dart';
import 'package:numlab_frontend/features/auth/presentation/bloc/bloc.dart';
import 'package:numlab_frontend/features/solvers/domain/models/models.dart';
import 'package:numlab_frontend/features/solvers/presentation/screens/screens.dart';

class MockAuthBloc extends Fake implements AuthBloc {
  MockAuthBloc(this._initialState) {
    _state = _initialState;
  }

  final AuthState _initialState;
  late AuthState _state;
  final StreamController<AuthState> _controller =
      StreamController<AuthState>.broadcast();
  final List<AuthEvent> recordedEvents = [];

  @override
  AuthState get state => _state;

  @override
  Stream<AuthState> get stream => _controller.stream;

  @override
  void add(AuthEvent event) {
    recordedEvents.add(event);
  }

  void emitState(AuthState newState) {
    _state = newState;
    _controller.add(newState);
  }

  @override
  Future<void> close() async {
    await _controller.close();
  }
}

void main() {
  for (final category in SolverCategory.values) {
    testWidgets('Home Explorer reaches ${category.displayName} workspace', (
      tester,
    ) async {
      final auth = MockAuthBloc(const AuthUnauthenticated());
      addTearDown(auth.close);
      final method = SolverMethodRegistry.getByCategory(category).first;
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) => BlocProvider<AuthBloc>.value(
              value: auth,
              child: HomeScreen(
                showExplorer: state.uri.queryParameters['view'] == 'explore',
              ),
            ),
          ),
          GoRoute(
            path: '/explore',
            builder: (context, state) => BlocProvider<AuthBloc>.value(
              value: auth,
              child: const HomeScreen(
                showExplorer: true,
              ),
            ),
          ),
          GoRoute(
            path: '/workspace/:categoryId',
            builder: (context, state) => Scaffold(
              body: Text('Workspace: ${state.pathParameters['categoryId']}'),
            ),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('home_explore_button')));
      await tester.pumpAndSettle();
      final field = find.byType(TextField);
      await tester.enterText(field, method.name);
      await tester.pumpAndSettle();
      final card = find.byKey(Key('discovery_method_${method.id}'));
      await tester.scrollUntilVisible(
        card,
        150,
        scrollable: find
            .descendant(
              of: find.byKey(const Key('solver_explorer')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.ensureVisible(card);
      await tester.pumpAndSettle();
      await tester.tap(card);
      await tester.pumpAndSettle();
      expect(find.text('Workspace: ${category.id}'), findsOneWidget);
      expect(
        router.routeInformationProvider.value.uri.queryParameters['method'],
        method.id,
      );
      expect(auth.recordedEvents, isEmpty);
    });
  }

  testWidgets(
    'Home updates identity and guest sign-in without session actions',
    (tester) async {
      final auth = MockAuthBloc(const AuthLoading());
      addTearDown(auth.close);
      await tester.pumpWidget(
        MaterialApp(
          home: BlocProvider<AuthBloc>.value(
            value: auth,
            child: const HomeScreen(),
          ),
        ),
      );
      expect(find.byKey(const Key('home_hero')), findsOneWidget);
      auth.emitState(
        AuthAuthenticated(
          user: User(
            id: 'user',
            email: 'gauss@example.com',
            emailVerified: true,
            createdAt: DateTime(2026),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Hi gauss,'), findsOneWidget);
      expect(find.text('G'), findsOneWidget);
      expect(find.text('gauss@example.com'), findsNothing);
      expect(find.byKey(const Key('appbar_profile_button')), findsOneWidget);
      auth.emitState(const AuthUnauthenticated());
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('appbar_profile_button')), findsNothing);
      expect(find.byKey(const Key('home_login_button')), findsOneWidget);
      expect(find.textContaining('Log Out'), findsNothing);
      expect(auth.recordedEvents, isEmpty);
    },
  );
}
