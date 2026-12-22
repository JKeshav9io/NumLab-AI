import 'dart:convert';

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
  static const String _tokenPairKey = 'numlab_token_pair';
  static const String preferencesKey = 'numlab_preferences';

  Future<void> _pending = Future<void>.value();
  bool _tokensCleared = false;

  Future<T> _serialize<T>(Future<T> Function() operation) {
    final next = _pending.then((_) => operation());
    _pending = next.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return next;
  }

  @override
  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) => _serialize(() async {
    await _storage.write(
      key: _tokenPairKey,
      value: jsonEncode([accessToken, refreshToken]),
    );
    _tokensCleared = false;
  });

  @override
  Future<String?> getAccessToken() => _readToken(_accessTokenKey, 0);

  @override
  Future<String?> getRefreshToken() => _readToken(_refreshTokenKey, 1);

  Future<String?> _readToken(String legacyKey, int index) =>
      _serialize(() async {
        if (_tokensCleared) return null;
        try {
          final pair = await _storage.read(key: _tokenPairKey);
          if (pair == null) return await _storage.read(key: legacyKey);
          final tokens = jsonDecode(pair) as List<dynamic>;
          return tokens[index] as String;
        } on Object catch (_) {
          await _clearTokens();
          return null;
        }
      });

  @override
  Future<void> clearTokens() => _serialize(_clearTokens);

  Future<void> _clearTokens() async {
    _tokensCleared = true;
    try {
      await Future.wait([
        _storage.delete(key: _accessTokenKey),
        _storage.delete(key: _refreshTokenKey),
      ]);
      await _storage.delete(key: _tokenPairKey);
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
