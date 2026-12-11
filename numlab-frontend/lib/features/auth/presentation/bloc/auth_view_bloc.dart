import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:numlab_frontend/features/auth/presentation/bloc/bloc.dart';

enum AuthViewOperation {
  login,
  register,
  refreshProfile,
  logout,
  logoutAll,
  updateName,
}

sealed class AuthViewEvent extends Equatable {
  const AuthViewEvent();
  @override
  bool get stringify => false;
  @override
  List<Object?> get props => [];
}

final class AuthViewActionRequested extends AuthViewEvent {
  const AuthViewActionRequested(this.action);
  final AuthEvent action;
  @override
  List<Object?> get props => [action];
}

final class AuthPasswordVisibilityToggled extends AuthViewEvent {
  const AuthPasswordVisibilityToggled();
}

final class AuthNameEditStarted extends AuthViewEvent {
  const AuthNameEditStarted(this.name);
  final String name;
  @override
  List<Object?> get props => [name];
}

final class AuthNameChanged extends AuthViewEvent {
  const AuthNameChanged(this.name);
  final String name;
  @override
  List<Object?> get props => [name];
}

final class AuthNameCleared extends AuthViewEvent {
  const AuthNameCleared();
}

final class _AuthViewSessionChanged extends AuthViewEvent {
  const _AuthViewSessionChanged(this.state);
  final AuthState state;
  @override
  List<Object?> get props => [state];
}

class AuthViewState extends Equatable {
  const AuthViewState({
    this.passwordVisible = false,
    this.pending,
    this.nameDraft = '',
    this.originalName = '',
  });
  final bool passwordVisible;
  final AuthViewOperation? pending;
  final String nameDraft;
  final String originalName;
  bool get nameDirty => nameDraft.trim() != originalName;
  String? get nameError => nameDraft.trim().isEmpty
      ? 'Enter your full name.'
      : nameDraft.trim().length > 100
      ? 'Use 100 characters or fewer.'
      : null;
  @override
  List<Object?> get props => [
    passwordVisible,
    pending,
    nameDraft,
    originalName,
  ];
}

/// Route-local interaction state only. AuthBloc still owns every session action.
/// Credentials are forwarded as the original event, never stored in view state.
class AuthViewBloc extends Bloc<AuthViewEvent, AuthViewState> {
  AuthViewBloc({required AuthBloc authBloc})
    : _auth = authBloc,
      super(const AuthViewState()) {
    on<AuthNameEditStarted>((event, emit) {
      final auth = _auth.state;
      _nameOwner = auth is AuthAuthenticated ? auth.user.id : null;
      _nameSessionValid = _nameOwner != null;
      emit(AuthViewState(nameDraft: event.name, originalName: event.name));
    });
    on<AuthNameChanged>((event, emit) {
      if (state.pending != null) return;
      emit(
        AuthViewState(nameDraft: event.name, originalName: state.originalName),
      );
    });
    on<AuthNameCleared>((event, emit) {
      if (state.pending != null) return;
      emit(AuthViewState(originalName: state.originalName));
    });
    on<AuthPasswordVisibilityToggled>((event, emit) {
      if (state.pending != null || _auth.state is AuthLoading) return;
      emit(AuthViewState(passwordVisible: !state.passwordVisible));
    });
    on<AuthViewActionRequested>((event, emit) {
      if (state.pending != null ||
          _auth.state is AuthLoading ||
          _sessionClosed) {
        return;
      }
      final operation = switch (event.action) {
        AuthLoginRequested() => AuthViewOperation.login,
        AuthRegisterRequested() => AuthViewOperation.register,
        AuthGetCurrentUserRequested() => AuthViewOperation.refreshProfile,
        AuthLogoutRequested() => AuthViewOperation.logout,
        AuthLogoutAllRequested() => AuthViewOperation.logoutAll,
        AuthNameUpdateRequested() => AuthViewOperation.updateName,
        _ => null,
      };
      if (operation == null) return;
      if (operation == AuthViewOperation.updateName &&
          (!_nameSessionValid ||
              _auth.state is! AuthAuthenticated ||
              (_auth.state as AuthAuthenticated).user.id != _nameOwner ||
              !state.nameDirty ||
              state.nameError != null)) {
        return;
      }
      if ((operation == AuthViewOperation.logout ||
              operation == AuthViewOperation.logoutAll) &&
          _auth.state is! AuthAuthenticated) {
        return;
      }
      emit(
        AuthViewState(
          passwordVisible: state.passwordVisible,
          pending: operation,
          nameDraft: state.nameDraft,
          originalName: state.originalName,
        ),
      );
      _auth.add(event.action);
    });
    on<_AuthViewSessionChanged>((event, emit) {
      if (_nameOwner != null &&
          (event.state is! AuthAuthenticated ||
              (event.state as AuthAuthenticated).user.id != _nameOwner)) {
        _nameSessionValid = false;
        emit(const AuthViewState());
        return;
      }
      if (event.state case AuthAuthenticated(isUpdatingName: true)) return;
      if (event.state is! AuthLoading) {
        emit(
          AuthViewState(
            passwordVisible: state.passwordVisible,
            nameDraft: state.nameDraft,
            originalName: state.originalName,
          ),
        );
      }
    });
    _subscription = _auth.stream.listen((state) {
      if (!isClosed) add(_AuthViewSessionChanged(state));
    }, onDone: () => _sessionClosed = true);
  }
  bool _sessionClosed = false;
  String? _nameOwner;
  bool _nameSessionValid = false;
  final AuthBloc _auth;
  late final StreamSubscription<AuthState> _subscription;
  @override
  Future<void> close() async {
    await _subscription.cancel();
    await super.close();
  }
}
