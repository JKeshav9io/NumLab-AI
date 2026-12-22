import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:numlab_frontend/core/storage/secure_storage_service.dart';

class FakeFlutterSecureStorage extends Fake implements FlutterSecureStorage {
  final Map<String, String> store = {};
  bool failReads = false;
  bool failWrites = false;
  bool failDeletes = false;

  @override
  Future<void> write({
    required String key,
    required String? value,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (failWrites) throw StateError('Storage write unavailable');
    if (value != null) {
      store[key] = value;
    } else {
      store.remove(key);
    }
  }

  @override
  Future<String?> read({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (failReads) throw StateError('Storage read unavailable');
    return store[key];
  }

  @override
  Future<void> delete({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (failDeletes) throw StateError('Credential deletion unavailable');
    store.remove(key);
  }

  @override
  Future<void> deleteAll({
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async => store.clear();
}

/// Models the web plugin's asynchronous first-use AES key initialization.
/// Parallel writes can each create a key before either stores it; only the
/// ciphertext encrypted with the last stored key remains readable.
class ColdKeyFlutterSecureStorage extends FakeFlutterSecureStorage {
  ColdKeyFlutterSecureStorage({this.failFirstWrite = false});

  bool failFirstWrite;
  int? _key;
  int _nextKey = 0;
  final _ciphertext = <String, (int, String)>{};

  @override
  Future<void> write({
    required String key,
    required String? value,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (failFirstWrite) {
      failFirstWrite = false;
      throw StateError('Storage needs recovery');
    }
    var encryptionKey = _key;
    if (encryptionKey == null) {
      encryptionKey = ++_nextKey;
      await Future<void>.delayed(Duration.zero);
      _key = encryptionKey;
    }
    if (value != null) _ciphertext[key] = (encryptionKey, value);
  }

  @override
  Future<String?> read({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    final entry = _ciphertext[key];
    return entry?.$1 == _key ? entry?.$2 : null;
  }

  @override
  Future<void> deleteAll({
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    _ciphertext.clear();
    _key = null;
  }
}

void main() {
  group('SecureStorageServiceImpl', () {
    late FakeFlutterSecureStorage fakeStorage;
    late SecureStorageServiceImpl storageService;

    setUp(() {
      fakeStorage = FakeFlutterSecureStorage();
      storageService = SecureStorageServiceImpl(storage: fakeStorage);
    });

    test('saveTokens persists both access and refresh tokens', () async {
      await storageService.saveTokens(
        accessToken: 'access_123',
        refreshToken: 'refresh_456',
      );

      expect(fakeStorage.store.keys, ['numlab_token_pair']);
      expect(await storageService.getAccessToken(), 'access_123');
      expect(await storageService.getRefreshToken(), 'refresh_456');
    });

    test('a failed rotation leaves the previous pair intact', () async {
      await storageService.saveTokens(
        accessToken: 'first',
        refreshToken: 'second',
      );
      fakeStorage.failWrites = true;
      await expectLater(
        storageService.saveTokens(accessToken: 'third', refreshToken: 'fourth'),
        throwsStateError,
      );
      expect(await storageService.getAccessToken(), 'first');
      expect(await storageService.getRefreshToken(), 'second');
    });

    test('clear removes the pair and any legacy credentials', () async {
      fakeStorage.store['numlab_access_token'] = 'legacy-access';
      fakeStorage.store['numlab_refresh_token'] = 'legacy-refresh';
      await storageService.saveTokens(
        accessToken: 'rotated',
        refreshToken: 'new-refresh',
      );
      expect(await storageService.getAccessToken(), 'rotated');
      await storageService.clearTokens();
      expect(fakeStorage.store, isEmpty);
      expect(await storageService.getRefreshToken(), isNull);
    });

    for (final recovering in [false, true]) {
      test(
        recovering
            ? 'cold storage write failures propagate without a retry'
            : 'both tokens remain readable after cold key initialization',
        () async {
          final storage = SecureStorageServiceImpl(
            storage: ColdKeyFlutterSecureStorage(failFirstWrite: recovering),
          );
          final saved = storage.saveTokens(
            accessToken: 'fresh-access',
            refreshToken: 'fresh-refresh',
          );
          if (recovering) {
            await expectLater(saved, throwsStateError);
            return;
          }
          await saved;
          expect(await storage.getAccessToken(), 'fresh-access');
          expect(await storage.getRefreshToken(), 'fresh-refresh');
        },
      );
    }

    test('getAccessToken retrieves stored access token or null', () async {
      expect(await storageService.getAccessToken(), isNull);

      fakeStorage.store['numlab_access_token'] = 'jwt.access.token';
      expect(await storageService.getAccessToken(), 'jwt.access.token');
    });

    test('getRefreshToken retrieves stored refresh token or null', () async {
      expect(await storageService.getRefreshToken(), isNull);

      fakeStorage.store['numlab_refresh_token'] = 'jwt.refresh.token';
      expect(await storageService.getRefreshToken(), 'jwt.refresh.token');
    });

    test('clearTokens deletes both access and refresh tokens', () async {
      fakeStorage.store['numlab_access_token'] = 'acc_token';
      fakeStorage.store['numlab_refresh_token'] = 'ref_token';

      await storageService.clearTokens();

      expect(fakeStorage.store.containsKey('numlab_access_token'), isFalse);
      expect(fakeStorage.store.containsKey('numlab_refresh_token'), isFalse);
      expect(await storageService.getAccessToken(), isNull);
      expect(await storageService.getRefreshToken(), isNull);
    });

    for (final deletionFailure in [false, true]) {
      test(
        'credential cleanup preserves readable preferences, recovery=$deletionFailure',
        () async {
          fakeStorage.store.addAll({
            'numlab_access_token': 'access',
            'numlab_refresh_token': 'refresh',
            SecureStorageServiceImpl.preferencesKey:
                '{"version":1,"theme":"dark"}',
          });
          fakeStorage.failDeletes = deletionFailure;
          await storageService.clearTokens();
          expect(fakeStorage.store.keys, [
            SecureStorageServiceImpl.preferencesKey,
          ]);
          expect(
            fakeStorage.store[SecureStorageServiceImpl.preferencesKey],
            '{"version":1,"theme":"dark"}',
          );
        },
      );
    }

    test(
      'hasAccessToken returns true only when access token exists and non-empty',
      () async {
        expect(await storageService.hasAccessToken(), isFalse);

        fakeStorage.store['numlab_access_token'] = '';
        expect(await storageService.hasAccessToken(), isFalse);

        fakeStorage.store['numlab_access_token'] = 'valid.token';
        expect(await storageService.hasAccessToken(), isTrue);
      },
    );

    test(
      'hasRefreshToken returns true only when refresh token exists and non-empty',
      () async {
        expect(await storageService.hasRefreshToken(), isFalse);

        fakeStorage.store['numlab_refresh_token'] = '';
        expect(await storageService.hasRefreshToken(), isFalse);

        fakeStorage.store['numlab_refresh_token'] = 'valid.refresh';
        expect(await storageService.hasRefreshToken(), isTrue);
      },
    );

    test(
      'recovers gracefully and clears tokens if read throws decryption exception',
      () async {
        final failingStorage = _FailingFlutterSecureStorage();
        final failingService = SecureStorageServiceImpl(
          storage: failingStorage,
        );

        final token = await failingService.getAccessToken();
        expect(token, isNull);

        final refresh = await failingService.getRefreshToken();
        expect(refresh, isNull);
      },
    );
  });
}

class _FailingFlutterSecureStorage extends Fake
    implements FlutterSecureStorage {
  @override
  Future<String?> read({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    throw Exception('javax.crypto.BadPaddingException: Decryption failed');
  }

  @override
  Future<void> delete({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {}

  @override
  Future<void> deleteAll({
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {}
}
