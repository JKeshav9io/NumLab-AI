import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:fpdart/fpdart.dart';
import 'package:numlab_frontend/core/error/failures.dart';
import 'package:numlab_frontend/core/storage/secure_storage_service.dart';
import 'package:numlab_frontend/features/profile/domain/entities/profile_preferences.dart';
import 'package:numlab_frontend/features/profile/domain/repositories/preferences_repository.dart';
import 'package:numlab_frontend/features/solvers/domain/models/solver_method_registry.dart';

class PreferencesRepositoryImpl implements PreferencesRepository {
  const PreferencesRepositoryImpl({required FlutterSecureStorage storage})
    : _storage = storage;
  final FlutterSecureStorage _storage;
  static const String storageKey = SecureStorageServiceImpl.preferencesKey;

  @override
  Future<Either<Failure, ProfilePreferences>> read() async {
    try {
      final raw = await _storage.read(key: storageKey);
      if (raw == null) return const Right(ProfilePreferences());
      final data = jsonDecode(raw) as Map<String, dynamic>;
      if (data['version'] != 1) throw const FormatException();
      final theme = ThemePreference.values.byName(data['theme'] as String);
      final method = data['defaultMethodId'] as String?;
      if (method != null && SolverMethodRegistry.getById(method) == null) {
        throw const FormatException();
      }
      return Right(ProfilePreferences(theme: theme, defaultMethodId: method));
    } on Object {
      return const Left(
        ServerFailure(
          message:
              'Your preferences could not be restored. Please retry or choose your settings again.',
        ),
      );
    }
  }

  @override
  Future<Either<Failure, void>> save(ProfilePreferences preferences) async {
    try {
      await _storage.write(
        key: storageKey,
        value: jsonEncode({
          'version': 1,
          'theme': preferences.theme.name,
          'defaultMethodId': preferences.defaultMethodId,
        }),
      );
      return const Right(null);
    } on Object {
      return const Left(
        ServerFailure(
          message: 'Your preferences could not be saved. Please try again.',
        ),
      );
    }
  }
}
