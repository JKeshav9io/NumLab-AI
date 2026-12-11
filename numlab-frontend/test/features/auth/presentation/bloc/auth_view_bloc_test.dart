import 'package:flutter_test/flutter_test.dart';
import 'package:numlab_frontend/core/error/failures.dart';
import 'package:numlab_frontend/features/auth/presentation/bloc/auth_view_bloc.dart';
import 'package:numlab_frontend/features/auth/presentation/bloc/bloc.dart';

import '../../../../support/phase_six_support.dart';

Future<void> _flush() => Future<void>.delayed(Duration.zero);
void main() {
  for (final action in <AuthEvent>[
    const AuthLoginRequested(email: 'email', password: 'private-password'),
    const AuthRegisterRequested(email: 'email', password: 'private-password'),
    const AuthGetCurrentUserRequested(),
    const AuthLogoutRequested(),
    const AuthLogoutAllRequested(),
  ]) {
    test(
      'deduplicates pending ${action.runtimeType} and forwards unchanged',
      () async {
        final source = PhaseSixAuthSource(
          AuthAuthenticated(user: phaseSixUser),
        );
        final view = AuthViewBloc(authBloc: source)
          ..add(AuthViewActionRequested(action))
          ..add(AuthViewActionRequested(action));
        await _flush();
        expect(source.events, [same(action)]);
        expect(view.state.pending, isNotNull);
        source.change(const AuthLoading());
        await _flush();
        expect(view.state.pending, isNotNull);
        source.change(
          const AuthError(failure: NetworkFailure(message: 'retry')),
        );
        await _flush();
        expect(view.state.pending, isNull);
        view.add(AuthViewActionRequested(action));
        await _flush();
        // Logout cannot target a no-longer-authenticated account.
        expect(
          source.events.length,
          action is AuthLogoutRequested || action is AuthLogoutAllRequested
              ? 1
              : 2,
        );
        await view.close();
        expect(source.isClosed, isFalse);
        await source.close();
      },
    );
  }
  test(
    'visibility remains presentation-only and is locked while pending',
    () async {
      final source = PhaseSixAuthSource(const AuthUnauthenticated());
      final view = AuthViewBloc(authBloc: source)
        ..add(const AuthPasswordVisibilityToggled());
      await _flush();
      expect(view.state.passwordVisible, isTrue);
      expect(source.events, isEmpty);
      view.add(
        const AuthViewActionRequested(
          AuthLoginRequested(email: 'e', password: 'secret'),
        ),
      );
      await _flush();
      view.add(const AuthPasswordVisibilityToggled());
      await _flush();
      expect(view.state.passwordVisible, isTrue);
      expect(view.state.toString(), isNot(contains('secret')));
      expect(
        const AuthViewActionRequested(
          AuthLoginRequested(email: 'e', password: 'secret'),
        ).toString(),
        isNot(contains('secret')),
      );
      await view.close();
      await source.close();
    },
  );
  test(
    'loading session blocks new UI requests and view disposal cancels subscription',
    () async {
      final source = PhaseSixAuthSource(const AuthLoading());
      final view = AuthViewBloc(authBloc: source);
      expect(source.controller.hasListener, isTrue);
      view.add(
        const AuthViewActionRequested(
          AuthLoginRequested(email: 'e', password: 'p'),
        ),
      );
      await _flush();
      expect(source.events, isEmpty);
      await view.close();
      expect(source.controller.hasListener, isFalse);
      expect(source.isClosed, isFalse);
      source.change(const AuthUnauthenticated());
      await _flush();
      await source.close();
    },
  );
  test('closed session source cannot receive a stale UI request', () async {
    final source = PhaseSixAuthSource(const AuthUnauthenticated());
    final view = AuthViewBloc(authBloc: source);
    await source.close();
    await _flush();
    view.add(
      const AuthViewActionRequested(
        AuthLoginRequested(email: 'e', password: 'p'),
      ),
    );
    await _flush();
    expect(source.events, isEmpty);
    await view.close();
  });
}
