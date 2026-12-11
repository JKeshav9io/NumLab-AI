import 'package:flutter_test/flutter_test.dart';
import 'package:numlab_frontend/core/storage/secure_storage_service.dart';
import 'package:numlab_frontend/features/profile/data/repositories/preferences_repository_impl.dart';
import 'package:numlab_frontend/features/profile/domain/entities/profile_preferences.dart';

import '../../../core/storage/secure_storage_service_test.dart';

void main() {
  test(
    'read/write storage errors return recoverable failures without an unsaved record',
    () async {
      final storage = FakeFlutterSecureStorage()..failReads = true;
      final repository = PreferencesRepositoryImpl(storage: storage);
      expect((await repository.read()).isLeft(), isTrue);
      storage
        ..failReads = false
        ..failWrites = true;
      expect(
        (await repository.save(
          const ProfilePreferences(theme: ThemePreference.dark),
        )).isLeft(),
        isTrue,
      );
      expect(storage.store, isEmpty);
    },
  );
  test(
    'defaults, round trip with a new repository, and logout preservation',
    () async {
      final storage = FakeFlutterSecureStorage();
      final repository = PreferencesRepositoryImpl(storage: storage);
      expect(
        (await repository.read()).getOrElse((_) => throw StateError('read')),
        const ProfilePreferences(),
      );
      const preferences = ProfilePreferences(
        theme: ThemePreference.dark,
        defaultMethodId: 'bisection',
      );
      expect((await repository.save(preferences)).isRight(), isTrue);
      await SecureStorageServiceImpl(
        storage: storage,
      ).saveTokens(accessToken: 'access', refreshToken: 'refresh');
      await SecureStorageServiceImpl(storage: storage).clearTokens();
      final restored = await PreferencesRepositoryImpl(storage: storage).read();
      expect(restored.getOrElse((_) => throw StateError('read')), preferences);
      expect(storage.store.keys, [PreferencesRepositoryImpl.storageKey]);
    },
  );

  for (final corrupt in [
    'not-json',
    '{}',
    '{"version":2,"theme":"dark"}',
    '{"version":1,"theme":"unknown"}',
    '{"version":1,"theme":"dark","defaultMethodId":"missing-method"}',
  ]) {
    test('corrupt or stale preference is recoverable: $corrupt', () async {
      final storage = FakeFlutterSecureStorage()
        ..store[PreferencesRepositoryImpl.storageKey] = corrupt;
      expect(
        (await PreferencesRepositoryImpl(storage: storage).read()).isLeft(),
        isTrue,
      );
    });
  }
}
