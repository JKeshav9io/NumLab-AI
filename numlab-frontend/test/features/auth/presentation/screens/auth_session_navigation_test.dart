import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:numlab_frontend/core/error/failures.dart';
import 'package:numlab_frontend/core/router/app_router.dart';
import 'package:numlab_frontend/features/auth/presentation/bloc/bloc.dart';
import '../../../../support/history_route_dependencies.dart';
import '../../../../support/phase_six_support.dart';

void main() {
  setUp(registerHistoryRouteDependencies);
  Future<void> launch(
    WidgetTester tester,
    PhaseSixAuthFixture fixture,
    AppRouter router,
  ) async {
    await tester.pumpWidget(
      BlocProvider<AuthBloc>.value(
        value: fixture.bloc,
        child: MaterialApp.router(routerConfig: router.router),
      ),
    );
    fixture.bloc.add(const AuthInitializeRequested());
    await tester.pumpAndSettle();
  }

  Future<void> fill(WidgetTester tester, String prefix) async {
    await tester.enterText(
      find.byKey(Key('${prefix}_email_field')),
      '  student@example.com  ',
    );
    await tester.enterText(
      find.byKey(Key('${prefix}_password_field')),
      ' original-Pass1 ',
    );
  }

  void cleanup(
    WidgetTester tester,
    PhaseSixAuthFixture fixture,
    AppRouter router,
  ) {
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      router.dispose();
      await fixture.bloc.close();
    });
  }

  for (final registration in [false, true]) {
    final prefix = registration ? 'register' : 'login';
    for (final destination in [
      '/profile',
      '/history',
      '/history/550e8400-e29b-41d4-a716-446655440000',
      '/history/550e8400-e29b-41d4-a716-446655440000/report?source=history',
    ]) {
      testWidgets(
        '$prefix success retains intended destination $destination and saves exact tokens',
        (tester) async {
          final fixture = PhaseSixAuthFixture();
          final router = AppRouter(
            authBloc: fixture.bloc,
            initialLocation:
                '/${registration ? 'register' : 'login'}?from=${Uri.encodeComponent(destination)}',
          );
          cleanup(tester, fixture, router);
          await launch(tester, fixture, router);
          await fill(tester, prefix);
          await phaseSixTap(tester, '${prefix}_submit_button');
          await tester.pumpAndSettle();
          expect(
            router.router.routeInformationProvider.value.uri.toString(),
            destination,
          );
          expect(registration ? fixture.registerInputs : fixture.loginInputs, [
            {'email': 'student@example.com', 'password': ' original-Pass1 '},
          ]);
          expect(fixture.storage.accessToken, 'signed-in-access');
          expect(fixture.storage.refreshToken, 'signed-in-refresh');
          expect(fixture.storage.saveTokensCallCount, 1);
          expect(fixture.bloc.state, isA<AuthAuthenticated>());
          expect(find.byKey(Key('${prefix}_screen')), findsNothing);
          expect(tester.takeException(), isNull);
        },
      );
    }
    for (final failure in <Failure>[
      const AuthFailure(message: 'Invalid credentials.'),
      const ValidationFailure(
        message: 'Password must contain at least 8 characters and a digit.',
      ),
      const NetworkFailure(message: 'Offline. Please retry.'),
      const RateLimitFailure(
        message: 'Too many requests.',
        retryAfterSeconds: 30,
      ),
    ]) {
      testWidgets(
        '$prefix ${failure.runtimeType} preserves mapping, credentials and manual retry',
        (tester) async {
          final fixture = PhaseSixAuthFixture()..credentialFailure = failure;
          final router = AppRouter(
            authBloc: fixture.bloc,
            initialLocation: '/$prefix',
          );
          cleanup(tester, fixture, router);
          await launch(tester, fixture, router);
          await fill(tester, prefix);
          await phaseSixTap(tester, '${prefix}_submit_button');
          await tester.pumpAndSettle();
          expect(find.text(failure.message), findsOneWidget);
          expect(find.byKey(const Key('auth_error_banner')), findsOneWidget);
          expect(fixture.storage.saveTokensCallCount, 0);
          expect(
            registration ? fixture.registerInputs : fixture.loginInputs,
            hasLength(1),
          );
          fixture.credentialFailure = null;
          await phaseSixTap(tester, '${prefix}_submit_button');
          await tester.pumpAndSettle();
          expect(
            registration ? fixture.registerInputs : fixture.loginInputs,
            hasLength(2),
          );
          expect(fixture.storage.saveTokensCallCount, 1);
          expect(router.router.routeInformationProvider.value.uri.path, '/');
        },
      );
    }
  }

  testWidgets('login/register links retain encoded from through both flows', (
    tester,
  ) async {
    final fixture = PhaseSixAuthFixture();
    const destination = '/history/saved-run/report?source=history';
    final router = AppRouter(
      authBloc: fixture.bloc,
      initialLocation: '/login?from=${Uri.encodeComponent(destination)}',
    );
    cleanup(tester, fixture, router);
    await launch(tester, fixture, router);
    await phaseSixTap(tester, 'login_to_register_button');
    await tester.pumpAndSettle();
    expect(
      router.router.routeInformationProvider.value.uri.queryParameters['from'],
      destination,
    );
    await phaseSixTap(tester, 'register_to_login_button');
    await tester.pumpAndSettle();
    expect(
      router.router.routeInformationProvider.value.uri.queryParameters['from'],
      destination,
    );
    expect(fixture.loginInputs, isEmpty);
    expect(fixture.registerInputs, isEmpty);
  });

  for (final failure in <Failure?>[
    null,
    const AuthFailure(message: 'Revoked'),
    const NetworkFailure(message: 'Cannot restore while offline.'),
  ]) {
    testWidgets(
      'session restoration keeps existing token/guard behavior for $failure',
      (tester) async {
        final fixture = PhaseSixAuthFixture()..restoreFailure = failure;
        fixture.storage
          ..accessToken = 'cached-access'
          ..refreshToken = 'cached-refresh';
        final router = AppRouter(
          authBloc: fixture.bloc,
          initialLocation: '/profile',
        );
        cleanup(tester, fixture, router);
        await launch(tester, fixture, router);
        expect(fixture.currentUserCalls, 1);
        expect(fixture.loginInputs, isEmpty);
        expect(fixture.registerInputs, isEmpty);
        if (failure == null) {
          expect(find.byKey(const Key('profile_screen')), findsOneWidget);
          expect(fixture.storage.accessToken, 'cached-access');
        } else {
          expect(find.byKey(const Key('login_screen')), findsOneWidget);
          expect(
            router
                .router
                .routeInformationProvider
                .value
                .uri
                .queryParameters['from'],
            '/profile',
          );
          expect(
            fixture.storage.clearTokensCallCount,
            failure is AuthFailure ? 1 : 0,
          );
          if (failure is NetworkFailure) {
            expect(find.text(failure.message), findsOneWidget);
          }
        }
      },
    );
  }

  for (final all in [false, true]) {
    for (final failure in <Failure?>[
      null,
      const NetworkFailure(message: 'Logout endpoint unavailable'),
    ]) {
      testWidgets(
        'confirmed logout all=$all keeps current local cleanup policy when failure=$failure',
        (tester) async {
          final fixture = PhaseSixAuthFixture()..logoutFailure = failure;
          fixture.storage
            ..accessToken = 'cached-access'
            ..refreshToken = 'cached-refresh';
          final router = AppRouter(
            authBloc: fixture.bloc,
            initialLocation: '/profile',
          );
          cleanup(tester, fixture, router);
          await launch(tester, fixture, router);
          if (all) {
            await tester.ensureVisible(find.text('Account Information'));
            await tester.tap(find.text('Account Information'));
            await tester.pumpAndSettle();
            await tester.tap(find.byKey(const Key('account_settings_menu')));
            await tester.pumpAndSettle();
          }
          await phaseSixTap(
            tester,
            all ? 'profile_logout_all_button' : 'profile_logout_button',
          );
          await tester.pumpAndSettle();
          expect(fixture.logoutTokens, isEmpty);
          expect(fixture.logoutAllTokens, isEmpty);
          await phaseSixTap(tester, 'profile_logout_confirm');
          await tester.pumpAndSettle();
          expect(all ? fixture.logoutAllTokens : fixture.logoutTokens, [
            if (all) 'cached-access' else 'cached-refresh',
          ]);
          expect(fixture.storage.accessToken, isNull);
          expect(fixture.storage.refreshToken, isNull);
          expect(fixture.storage.clearTokensCallCount, 1);
          expect(find.byKey(const Key('login_screen')), findsOneWidget);
          expect(find.textContaining('All sessions revoked'), findsNothing);
        },
      );
    }
  }
}
