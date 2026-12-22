import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:numlab_frontend/features/profile/domain/entities/profile_preferences.dart';
import 'package:numlab_frontend/features/profile/domain/repositories/preferences_repository.dart';
import 'package:numlab_frontend/features/solvers/domain/models/solver_method_registry.dart';

sealed class PreferencesEvent extends Equatable {
  const PreferencesEvent();
  @override
  List<Object?> get props => [];
}

final class PreferencesRestored extends PreferencesEvent {
  const PreferencesRestored();
}

final class PreferenceThemeSelected extends PreferencesEvent {
  const PreferenceThemeSelected(this.theme);
  final ThemePreference theme;
  @override
  List<Object?> get props => [theme];
}

final class PreferenceMethodSelected extends PreferencesEvent {
  const PreferenceMethodSelected(this.methodId);
  final String? methodId;
  @override
  List<Object?> get props => [methodId];
}

class PreferencesState extends Equatable {
  const PreferencesState({
    this.preferences = const ProfilePreferences(),
    this.loading = true,
    this.error,
  });
  final ProfilePreferences preferences;
  final bool loading;
  final String? error;
  @override
  List<Object?> get props => [preferences, loading, error];
}

/// One serialized event stream owns restore and all durable preference writes.
class PreferencesBloc extends Bloc<PreferencesEvent, PreferencesState> {
  PreferencesBloc({required PreferencesRepository repository})
    : _repository = repository,
      super(const PreferencesState()) {
    on<PreferencesEvent>(
      _handle,
      transformer: (events, mapper) => events.asyncExpand(mapper),
    );
  }
  final PreferencesRepository _repository;
  bool _restored = false;

  Future<void> _handle(
    PreferencesEvent event,
    Emitter<PreferencesState> emit,
  ) async {
    if (event is PreferencesRestored) {
      // Repeating startup restore must not roll a later explicit choice back.
      if (_restored && state.error == null) return;
      emit(PreferencesState(preferences: state.preferences));
      final result = await _repository.read();
      if (isClosed || emit.isDone) return;
      _restored = true;
      result.fold(
        (failure) => emit(
          PreferencesState(
            preferences: state.preferences,
            loading: false,
            error: failure.message,
          ),
        ),
        (value) => emit(PreferencesState(preferences: value, loading: false)),
      );
      return;
    }
    final current = state.preferences;
    final next = switch (event) {
      PreferenceThemeSelected(:final theme) => ProfilePreferences(
        theme: theme,
        defaultMethodId: current.defaultMethodId,
      ),
      PreferenceMethodSelected(:final methodId) => ProfilePreferences(
        theme: current.theme,
        defaultMethodId: methodId,
      ),
      _ => current,
    };
    if (next.defaultMethodId != null &&
        SolverMethodRegistry.getById(next.defaultMethodId!) == null) {
      emit(
        PreferencesState(
          preferences: current,
          loading: false,
          error: 'This method is no longer available. Choose another method.',
        ),
      );
      return;
    }
    if (current == next && state.error == null) {
      emit(PreferencesState(preferences: current, loading: false));
      return;
    }
    emit(PreferencesState(preferences: current));
    final result = await _repository.save(next);
    if (isClosed || emit.isDone) return;
    _restored = true;
    result.fold(
      (failure) => emit(
        PreferencesState(
          preferences: current,
          loading: false,
          error: failure.message,
        ),
      ),
      (_) => emit(PreferencesState(preferences: next, loading: false)),
    );
  }
}
