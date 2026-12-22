import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:numlab_frontend/core/error/failures.dart';
import 'package:numlab_frontend/core/theme/theme.dart';
import 'package:numlab_frontend/features/auth/domain/entities/entities.dart';
import 'package:numlab_frontend/features/auth/presentation/bloc/bloc.dart';
import 'package:numlab_frontend/features/history/domain/entities/entities.dart';
import 'package:numlab_frontend/features/history/domain/usecases/get_history_runs_use_case.dart';

import '../features/auth/presentation/bloc/auth_bloc_test.dart' as existing;

final phaseSixUser = User(
  id: 'student',
  email: 'student@example.com',
  emailVerified: false,
  createdAt: DateTime.utc(2026, 10, 12),
);

class PhaseSixAuthSource extends Fake implements AuthBloc {
  PhaseSixAuthSource(this.current);
  AuthState current;
  final events = <AuthEvent>[];
  final controller = StreamController<AuthState>.broadcast();
  bool closed = false;
  @override
  AuthState get state => current;
  @override
  Stream<AuthState> get stream => controller.stream;
  @override
  bool get isClosed => closed;
  @override
  void add(AuthEvent event) => events.add(event);
  void change(AuthState state) {
    current = state;
    controller.add(state);
  }

  @override
  Future<void> close() async {
    closed = true;
    await controller.close();
  }
}

class PhaseSixHistoryUseCase extends Fake implements GetHistoryRunsUseCase {
  final limits = <int>[];
  Future<Either<Failure, PaginatedHistory>> Function()? handler;
  @override
  Future<Either<Failure, PaginatedHistory>> call({
    int limit = 20,
    int offset = 0,
  }) {
    limits.add(limit);
    return handler?.call() ??
        Future.value(
          const Right(
            PaginatedHistory(
              runs: [],
              pagination: Pagination(
                total: 42,
                limit: 1,
                offset: 0,
                hasMore: true,
              ),
            ),
          ),
        );
  }
}

Widget phaseSixHarness(
  Widget child,
  AuthBloc auth, {
  bool dark = false,
  double scale = 1,
  double keyboard = 0,
}) => BlocProvider<AuthBloc>.value(
  value: auth,
  child: MaterialApp(
    theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
    home: MediaQuery(
      data: MediaQueryData(
        disableAnimations: true,
        textScaler: TextScaler.linear(scale),
        viewInsets: EdgeInsets.only(bottom: keyboard),
      ),
      child: child,
    ),
  ),
);

Future<void> phaseSixTap(WidgetTester tester, String key) async {
  final target = find.byKey(Key(key));
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pump();
  await tester.pump();
}

/// Real AuthBloc and existing storage/use-case test adapters.
class PhaseSixAuthFixture {
  PhaseSixAuthFixture() {
    login.handler = ({required email, required password}) async {
      loginInputs.add({'email': email, 'password': password});
      return credentialFailure == null
          ? Right(result)
          : Left(credentialFailure!);
    };
    register.handler = ({required email, required password}) async {
      registerInputs.add({'email': email, 'password': password});
      return credentialFailure == null
          ? Right(result)
          : Left(credentialFailure!);
    };
    currentUser.handler = ({String? accessToken}) async {
      currentUserCalls++;
      return restoreFailure == null
          ? Right(currentUserValue)
          : Left(restoreFailure!);
    };
    logout.handler = ({required refreshToken}) async {
      logoutTokens.add(refreshToken);
      return logoutFailure == null ? const Right(null) : Left(logoutFailure!);
    };
    logoutAll.handler = ({String? accessToken}) async {
      logoutAllTokens.add(accessToken);
      return logoutFailure == null ? const Right(null) : Left(logoutFailure!);
    };
    refresh.handler = ({required refreshToken}) async => const Right(
      Token(
        accessToken: 'rotated-access',
        refreshToken: 'rotated-refresh',
        expiresIn: 900,
      ),
    );
    updateName.handler = (name) async {
      nameInputs.add(name);
      final result = await nameHandler?.call(name);
      if (result != null) {
        result.fold((_) {}, (user) => currentUserValue = user);
        return result;
      }
      currentUserValue = User(
        id: currentUserValue.id,
        email: currentUserValue.email,
        emailVerified: currentUserValue.emailVerified,
        createdAt: currentUserValue.createdAt,
        name: name,
      );
      return Right(currentUserValue);
    };
    bloc = AuthBloc(
      secureStorageService: storage,
      loginUseCase: login,
      registerUseCase: register,
      refreshTokenUseCase: refresh,
      logoutUseCase: logout,
      logoutAllUseCase: logoutAll,
      getCurrentUserUseCase: currentUser,
      updateUserNameUseCase: updateName,
    );
  }
  final storage = existing.MockSecureStorageService();
  final login = existing.MockLoginUseCase();
  final register = existing.MockRegisterUseCase();
  final currentUser = existing.MockGetCurrentUserUseCase();
  final updateName = existing.MockUpdateUserNameUseCase();
  User currentUserValue = phaseSixUser;
  Future<Either<Failure, User>> Function(String)? nameHandler;
  final nameInputs = <String>[];
  final logout = existing.MockLogoutUseCase();
  final logoutAll = existing.MockLogoutAllUseCase();
  final refresh = existing.MockRefreshTokenUseCase();
  late final AuthBloc bloc;
  Failure? credentialFailure;
  Failure? restoreFailure;
  Failure? logoutFailure;
  int currentUserCalls = 0;
  final loginInputs = <Map<String, String>>[];
  final registerInputs = <Map<String, String>>[];
  final logoutTokens = <String>[];
  final logoutAllTokens = <String?>[];
  AuthResult get result => AuthResult(
    user: phaseSixUser,
    tokens: const Token(
      accessToken: 'signed-in-access',
      refreshToken: 'signed-in-refresh',
      expiresIn: 900,
    ),
  );
}
