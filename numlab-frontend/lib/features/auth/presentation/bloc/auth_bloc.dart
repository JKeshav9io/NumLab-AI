import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:fpdart/fpdart.dart';
import 'package:numlab_frontend/core/error/failures.dart';
import 'package:numlab_frontend/core/storage/secure_storage_service.dart';
import 'package:numlab_frontend/features/auth/domain/entities/token.dart';
import 'package:numlab_frontend/features/auth/domain/entities/user.dart';
import 'package:numlab_frontend/features/auth/domain/usecases/usecases.dart';
import 'package:numlab_frontend/features/auth/presentation/bloc/auth_event.dart';
import 'package:numlab_frontend/features/auth/presentation/bloc/auth_state.dart';

/// BLoC managing application-wide authentication state and token lifecycles.
class AuthBloc extends Bloc<AuthEvent, AuthState> {
  AuthBloc({
    required SecureStorageService secureStorageService,
    required LoginUseCase loginUseCase,
    required RegisterUseCase registerUseCase,
    required RefreshTokenUseCase refreshTokenUseCase,
    required LogoutUseCase logoutUseCase,
    required LogoutAllUseCase logoutAllUseCase,
    required GetCurrentUserUseCase getCurrentUserUseCase,
    UpdateUserNameUseCase? updateUserNameUseCase,
    void Function()? onSessionChanging,
    void Function()? onSessionStarted,
  }) : _secureStorageService = secureStorageService,
       _loginUseCase = loginUseCase,
       _registerUseCase = registerUseCase,
       _refreshTokenUseCase = refreshTokenUseCase,
       _logoutUseCase = logoutUseCase,
       _logoutAllUseCase = logoutAllUseCase,
       _getCurrentUserUseCase = getCurrentUserUseCase,
       _updateUserNameUseCase = updateUserNameUseCase,
       _onSessionChanging = onSessionChanging,
       _onSessionStarted = onSessionStarted,
       super(const AuthInitial()) {
    on<AuthInitializeRequested>(_onInitializeRequested);
    on<AuthLoginRequested>(_onLoginRequested);
    on<AuthRegisterRequested>(_onRegisterRequested);
    on<AuthLogoutRequested>(_onLogoutRequested);
    on<AuthLogoutAllRequested>(_onLogoutAllRequested);
    on<AuthSessionRefreshRequested>(_onSessionRefreshRequested);
    on<AuthGetCurrentUserRequested>(_onGetCurrentUserRequested);
    on<AuthSessionRevoked>(_onSessionRevoked);
    on<AuthNameUpdateRequested>(_onNameUpdateRequested);
  }

  final SecureStorageService _secureStorageService;
  final LoginUseCase _loginUseCase;
  final RegisterUseCase _registerUseCase;
  final RefreshTokenUseCase _refreshTokenUseCase;
  final LogoutUseCase _logoutUseCase;
  final LogoutAllUseCase _logoutAllUseCase;
  final GetCurrentUserUseCase _getCurrentUserUseCase;
  final UpdateUserNameUseCase? _updateUserNameUseCase;
  final void Function()? _onSessionChanging;
  final void Function()? _onSessionStarted;

  Future<Either<Failure, User>>? _inFlightCurrentUserFuture;
  int _sessionGeneration = 0;
  int _profileRevision = 0;

  void notifySessionRevoked() {
    add(AuthSessionRevoked(clearedGeneration: _sessionGeneration));
  }

  void _invalidateSession() {
    _onSessionChanging?.call();
    _sessionGeneration++;
    _profileRevision++;
    _inFlightCurrentUserFuture = null;
  }

  bool _owns(int generation, Emitter<AuthState> emit) =>
      !isClosed && !emit.isDone && generation == _sessionGeneration;

  Future<Either<Failure, User>> _fetchCurrentUserSingleFlight() {
    final activeFuture = _inFlightCurrentUserFuture;
    if (activeFuture != null) {
      return activeFuture;
    }
    final future = _getCurrentUserUseCase();
    _inFlightCurrentUserFuture = future;
    return future.whenComplete(() {
      if (identical(_inFlightCurrentUserFuture, future)) {
        _inFlightCurrentUserFuture = null;
      }
    });
  }

  Future<void> _onInitializeRequested(
    AuthInitializeRequested event,
    Emitter<AuthState> emit,
  ) async {
    if (state is AuthLoading) {
      return;
    }
    emit(const AuthLoading());

    final generation = _sessionGeneration;
    final hasRefreshToken = await _secureStorageService.hasRefreshToken();
    if (!_owns(generation, emit)) return;
    if (!hasRefreshToken) {
      emit(const AuthUnauthenticated());
      return;
    }

    final userResult = await _fetchCurrentUserSingleFlight();
    if (!_owns(generation, emit)) return;
    await userResult.fold(
      (failure) async {
        if (failure is AuthFailure) {
          await _secureStorageService.clearTokens();
          emit(const AuthUnauthenticated());
        } else {
          emit(AuthError(failure: failure));
        }
      },
      (user) async {
        emit(AuthAuthenticated(user: user));
      },
    );
  }

  Future<void> _onLoginRequested(
    AuthLoginRequested event,
    Emitter<AuthState> emit,
  ) async {
    _invalidateSession();
    final generation = _sessionGeneration;
    emit(const AuthLoading());

    final result = await _loginUseCase(
      email: event.email,
      password: event.password,
    );
    if (!_owns(generation, emit)) return;

    await result.fold(
      (failure) async {
        emit(AuthError(failure: failure));
      },
      (authResult) async {
        if (!await _saveTokens(authResult.tokens, emit)) return;
        if (!_owns(generation, emit)) return;
        emit(AuthAuthenticated(user: authResult.user));
      },
    );
  }

  Future<void> _onRegisterRequested(
    AuthRegisterRequested event,
    Emitter<AuthState> emit,
  ) async {
    _invalidateSession();
    final generation = _sessionGeneration;
    emit(const AuthLoading());

    final result = await _registerUseCase(
      email: event.email,
      password: event.password,
    );
    if (!_owns(generation, emit)) return;

    await result.fold(
      (failure) async {
        emit(AuthError(failure: failure));
      },
      (authResult) async {
        if (!await _saveTokens(authResult.tokens, emit)) return;
        if (!_owns(generation, emit)) return;
        emit(AuthAuthenticated(user: authResult.user));
      },
    );
  }

  Future<void> _onLogoutRequested(
    AuthLogoutRequested event,
    Emitter<AuthState> emit,
  ) async {
    _invalidateSession();
    final generation = _sessionGeneration;
    emit(const AuthLoading());

    final refreshToken = await _secureStorageService.getRefreshToken();
    if (!_owns(generation, emit)) return;
    if (refreshToken != null && refreshToken.isNotEmpty) {
      await _logoutUseCase(refreshToken: refreshToken);
    }

    if (!_owns(generation, emit)) return;
    _onSessionChanging?.call();
    await _secureStorageService.clearTokens();
    if (!_owns(generation, emit)) return;
    emit(const AuthUnauthenticated());
  }

  Future<void> _onLogoutAllRequested(
    AuthLogoutAllRequested event,
    Emitter<AuthState> emit,
  ) async {
    _invalidateSession();
    final generation = _sessionGeneration;
    emit(const AuthLoading());

    final accessToken = await _secureStorageService.getAccessToken();
    if (!_owns(generation, emit)) return;
    await _logoutAllUseCase(accessToken: accessToken);

    if (!_owns(generation, emit)) return;
    _onSessionChanging?.call();
    await _secureStorageService.clearTokens();
    if (!_owns(generation, emit)) return;
    emit(const AuthUnauthenticated());
  }

  Future<void> _onSessionRefreshRequested(
    AuthSessionRefreshRequested event,
    Emitter<AuthState> emit,
  ) async {
    _invalidateSession();
    final generation = _sessionGeneration;
    emit(const AuthLoading());

    final refreshToken = await _secureStorageService.getRefreshToken();
    if (!_owns(generation, emit)) return;
    if (refreshToken == null || refreshToken.isEmpty) {
      await _secureStorageService.clearTokens();
      emit(const AuthUnauthenticated());
      return;
    }

    final tokenResult = await _refreshTokenUseCase(
      refreshToken: refreshToken,
    );
    if (!_owns(generation, emit)) return;

    await tokenResult.fold(
      (failure) async {
        if (failure is AuthFailure) {
          await _secureStorageService.clearTokens();
          emit(const AuthUnauthenticated());
        } else {
          emit(AuthError(failure: failure));
        }
      },
      (token) async {
        if (!await _saveTokens(token, emit)) return;
        if (!_owns(generation, emit)) return;

        final userResult = await _fetchCurrentUserSingleFlight();
        if (!_owns(generation, emit)) return;
        userResult.fold(
          (failure) {
            emit(AuthError(failure: failure));
          },
          (user) {
            emit(AuthAuthenticated(user: user));
          },
        );
      },
    );
  }

  Future<void> _onGetCurrentUserRequested(
    AuthGetCurrentUserRequested event,
    Emitter<AuthState> emit,
  ) async {
    if (state is AuthLoading && _inFlightCurrentUserFuture == null) {
      return;
    }
    if (state case AuthAuthenticated(isUpdatingName: true)) return;
    final generation = _sessionGeneration;
    final revision = _profileRevision;
    emit(const AuthLoading());

    final userResult = await _fetchCurrentUserSingleFlight();
    if (!_owns(generation, emit) || revision != _profileRevision) return;
    await userResult.fold(
      (failure) async {
        if (failure is AuthFailure) {
          await _secureStorageService.clearTokens();
          emit(const AuthUnauthenticated());
        } else {
          emit(AuthError(failure: failure));
        }
      },
      (user) async {
        emit(AuthAuthenticated(user: user));
      },
    );
  }

  Future<bool> _saveTokens(Token tokens, Emitter<AuthState> emit) async {
    try {
      _onSessionChanging?.call();
      await _secureStorageService.saveTokens(
        accessToken: tokens.accessToken,
        refreshToken: tokens.refreshToken,
      );
      _onSessionStarted?.call();
      return true;
    } on Object {
      await _secureStorageService.clearTokens();
      emit(const AuthUnauthenticated());
      return false;
    }
  }

  Future<void> _onSessionRevoked(
    AuthSessionRevoked event,
    Emitter<AuthState> emit,
  ) async {
    final clearedGeneration = event.clearedGeneration;
    if (clearedGeneration != null && clearedGeneration != _sessionGeneration) {
      return;
    }
    _invalidateSession();
    final generation = _sessionGeneration;
    if (clearedGeneration == null) await _secureStorageService.clearTokens();
    if (!_owns(generation, emit)) return;
    emit(const AuthUnauthenticated());
  }

  Future<void> _onNameUpdateRequested(
    AuthNameUpdateRequested event,
    Emitter<AuthState> emit,
  ) async {
    final before = state;
    final update = _updateUserNameUseCase;
    if (before is! AuthAuthenticated ||
        before.isUpdatingName ||
        update == null) {
      return;
    }
    final name = event.name.trim();
    if (name.isEmpty || name.length > 100 || name == before.user.displayName) {
      return;
    }
    final generation = _sessionGeneration;
    final revision = ++_profileRevision;
    _inFlightCurrentUserFuture = null;
    emit(
      AuthAuthenticated(
        user: before.user,
        isUpdatingName: true,
        nameUpdateRevision: before.nameUpdateRevision,
      ),
    );
    final result = await update(name);
    if (!_owns(generation, emit) || revision != _profileRevision) return;
    final current = state;
    if (current is! AuthAuthenticated || current.user.id != before.user.id) {
      return;
    }
    result.fold(
      (failure) => emit(
        AuthAuthenticated(
          user: current.user,
          nameUpdateFailure: failure,
          nameUpdateRevision: current.nameUpdateRevision,
        ),
      ),
      (user) {
        if (user.id != current.user.id) {
          emit(
            AuthAuthenticated(
              user: current.user,
              nameUpdateFailure: const ServerFailure(
                message: 'Unable to update your name. Please retry.',
              ),
              nameUpdateRevision: current.nameUpdateRevision,
            ),
          );
          return;
        }
        emit(
          AuthAuthenticated(
            user: user,
            nameUpdateRevision: current.nameUpdateRevision + 1,
          ),
        );
      },
    );
  }
}
