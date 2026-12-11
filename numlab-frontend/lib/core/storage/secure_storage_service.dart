import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Contract for persistent secure key-value token storage.
abstract interface class SecureStorageService {
  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  });

  Future<String?> getAccessToken();

  Future<String?> getRefreshToken();

  Future<void> clearTokens();

  Future<bool> hasAccessToken();

  Future<bool> hasRefreshToken();
}

/// Production implementation of [SecureStorageService] using [FlutterSecureStorage].
/// Configures hardware-backed Keychain on iOS and encrypted storage on Android.
class SecureStorageServiceImpl implements SecureStorageService {
  SecureStorageServiceImpl({FlutterSecureStorage? storage})
    : _storage =
          storage ??
          const FlutterSecureStorage(
            iOptions: IOSOptions(
              accessibility: KeychainAccessibility.first_unlock,
            ),
          );

  final FlutterSecureStorage _storage;

  static const String _accessTokenKey = 'numlab_access_token';
  static const String _refreshTokenKey = 'numlab_refresh_token';
  static const String preferencesKey = 'numlab_preferences';

  @override
  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    // The web plugin must finish creating its encryption key before the second write.
    await _storage.write(key: _accessTokenKey, value: accessToken);
    await _storage.write(key: _refreshTokenKey, value: refreshToken);
  }

  @override
  Future<String?> getAccessToken() async {
    try {
      return await _storage.read(key: _accessTokenKey);
    } on Object catch (_) {
      await clearTokens();
      return null;
    }
  }

  @override
  Future<String?> getRefreshToken() async {
    try {
      return await _storage.read(key: _refreshTokenKey);
    } on Object catch (_) {
      await clearTokens();
      return null;
    }
  }

  @override
  Future<void> clearTokens() async {
    try {
      await Future.wait([
        _storage.delete(key: _accessTokenKey),
        _storage.delete(key: _refreshTokenKey),
      ]);
    } on Object catch (_) {
      String? preferences;
      try {
        preferences = await _storage.read(key: preferencesKey);
      } on Object {
        // Unreadable encrypted settings cannot be recovered as plaintext.
      }
      try {
        await _storage.deleteAll();
        if (preferences != null) {
          await _storage.write(key: preferencesKey, value: preferences);
        }
      } on Object catch (_) {
        // Silently handle if storage deletion fails
      }
    }
  }

  @override
  Future<bool> hasAccessToken() async {
    final token = await getAccessToken();
    return token != null && token.isNotEmpty;
  }

  @override
  Future<bool> hasRefreshToken() async {
    final token = await getRefreshToken();
    return token != null && token.isNotEmpty;
  }
}
