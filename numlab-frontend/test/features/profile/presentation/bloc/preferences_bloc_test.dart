import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:numlab_frontend/core/error/failures.dart';
import 'package:numlab_frontend/features/profile/domain/entities/profile_preferences.dart';
import 'package:numlab_frontend/features/profile/domain/repositories/preferences_repository.dart';
import 'package:numlab_frontend/features/profile/presentation/bloc/preferences_bloc.dart';

class MemoryPreferencesRepository implements PreferencesRepository {
  ProfilePreferences value = const ProfilePreferences();
  Failure? readFailure;
  Failure? writeFailure;
  Completer<void>? readGate;
  Completer<void>? writeGate;
  int writes = 0;
  @override
  Future<Either<Failure, ProfilePreferences>> read() async {
    await readGate?.future;
    return readFailure == null ? Right(value) : Left(readFailure!);
  }

  @override
  Future<Either<Failure, void>> save(ProfilePreferences preferences) async {
    writes++;
    await writeGate?.future;
    if (writeFailure != null) return Left(writeFailure!);
    value = preferences;
    return const Right(null);
  }
}

Future<void> flushPreferences() async {
  await Future<void>.delayed(Duration.zero);
  await Future<void>.delayed(Duration.zero);
}

void main() {
  test(
    'restore and rapid writes serialize; stale restore never rolls a choice back',
    () async {
      final repository = MemoryPreferencesRepository()
        ..readGate = Completer<void>();
      final bloc = PreferencesBloc(repository: repository);
      addTearDown(bloc.close);
      bloc
        ..add(const PreferencesRestored())
        ..add(const PreferenceThemeSelected(ThemePreference.dark))
        ..add(const PreferenceThemeSelected(ThemePreference.light));
      await flushPreferences();
      expect(repository.writes, 0);
      repository.readGate!.complete();
      await flushPreferences();
      expect(repository.writes, 2);
      expect(bloc.state.preferences.theme, ThemePreference.light);
      bloc.add(const PreferencesRestored());
      await flushPreferences();
      expect(bloc.state.preferences.theme, ThemePreference.light);
    },
  );

  test(
    'pending and failed writes retain the committed choice and permit retry',
    () async {
      final repository = MemoryPreferencesRepository();
      final bloc = PreferencesBloc(repository: repository)
        ..add(const PreferencesRestored());
      addTearDown(bloc.close);
      await flushPreferences();
      repository
        ..writeGate = Completer<void>()
        ..writeFailure = const ServerFailure(message: 'Storage unavailable');
      bloc.add(const PreferenceThemeSelected(ThemePreference.dark));
      await flushPreferences();
      expect(bloc.state.loading, isTrue);
      expect(bloc.state.preferences.theme, ThemePreference.system);
      repository.writeGate!.complete();
      await flushPreferences();
      expect(bloc.state.error, 'Storage unavailable');
      expect(bloc.state.preferences.theme, ThemePreference.system);
      repository.writeFailure = null;
      bloc.add(const PreferenceThemeSelected(ThemePreference.dark));
      await flushPreferences();
      expect(bloc.state.preferences.theme, ThemePreference.dark);
      expect(bloc.state.error, isNull);
    },
  );

  test(
    'missing storage recovers and method defaults persist or clear without extra writes',
    () async {
      final repository = MemoryPreferencesRepository()
        ..readFailure = const ServerFailure(message: 'Retry storage');
      final bloc = PreferencesBloc(repository: repository)
        ..add(const PreferencesRestored());
      addTearDown(bloc.close);
      await flushPreferences();
      expect(bloc.state.error, 'Retry storage');
      bloc.add(const PreferenceMethodSelected('bisection'));
      await flushPreferences();
      expect(bloc.state.preferences.defaultMethodId, 'bisection');
      bloc.add(const PreferenceMethodSelected('bisection'));
      await flushPreferences();
      expect(repository.writes, 1);
      bloc.add(const PreferenceMethodSelected('unknown'));
      await flushPreferences();
      expect(bloc.state.error, isNotNull);
      expect(repository.writes, 1);
      bloc.add(const PreferenceMethodSelected(null));
      await flushPreferences();
      expect(bloc.state.preferences.defaultMethodId, isNull);
      expect(repository.writes, 2);
    },
  );
}
