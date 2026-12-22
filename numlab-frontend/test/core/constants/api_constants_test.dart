import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:numlab_frontend/core/constants/api_constants.dart';
import 'package:numlab_frontend/core/network/dio_client.dart';
import 'package:numlab_frontend/core/storage/secure_storage_service.dart';

class _MockSecureStorageService implements SecureStorageService {
  @override
  Future<String?> getAccessToken() async => null;

  @override
  Future<String?> getRefreshToken() async => null;

  @override
  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {}

  @override
  Future<void> clearTokens() async {}

  @override
  Future<bool> hasAccessToken() async => false;

  @override
  Future<bool> hasRefreshToken() async => false;
}

void main() {
  const configuredUrl = String.fromEnvironment('API_BASE_URL');
  const configuredHost = String.fromEnvironment('API_HOST');
  const configuredHostIp = String.fromEnvironment('HOST_IP');
  const physical =
      bool.fromEnvironment('IS_PHYSICAL_DEVICE') ||
      bool.fromEnvironment('PHYSICAL_DEVICE');
  const deviceBaseUrl = 'http://192.0.2.10:3000/api/v1';
  const explicitUrl = configuredUrl != ''
      ? configuredUrl
      : configuredHost != ''
      ? 'http://$configuredHost:3000/api/v1'
      : configuredHostIp != ''
      ? 'http://$configuredHostIp:3000/api/v1'
      : '';

  tearDown(() => debugDefaultTargetPlatformOverride = null);

  group('ApiConstants Configuration & Target Resolution', () {
    test('release endpoints use a credential-free, versioned HTTPS URL', () {
      expect(
        ApiConstants.validateReleaseBaseUrl('https://api.example.test/api/v1/'),
        'https://api.example.test/api/v1',
      );
    });

    for (final endpoint in [
      '',
      'http://api.example.test/api/v1',
      'https://api.example.test',
      'https://user:secret@api.example.test/api/v1',
      'https://api.example.test/api/v1?token=secret',
      'https://api.example.test/api/v1#secret',
      'https://localhost/api/v1',
      'https://10.0.2.2/api/v1',
    ]) {
      test('release rejects invalid endpoint case ${endpoint.hashCode}', () {
        expect(
          () => ApiConstants.validateReleaseBaseUrl(endpoint),
          throwsA(
            isA<StateError>().having(
              (error) => error.message,
              'message',
              isNot(contains('secret')),
            ),
          ),
        );
      });
    }

    test('defines the backend port and version prefix', () {
      expect(ApiConstants.defaultPort, equals(3000));
      expect(ApiConstants.apiPrefix, equals('/api/v1'));
    });

    test('defines correct Android emulator host and base URL', () {
      expect(ApiConstants.emulatorHost, equals('10.0.2.2'));
      expect(
        ApiConstants.emulatorBaseUrl,
        equals('http://10.0.2.2:3000/api/v1'),
      );
    });

    test('defines correct localhost base URL', () {
      expect(ApiConstants.localhostHost, equals('localhost'));
      expect(
        ApiConstants.localhostBaseUrl,
        equals('http://localhost:3000/api/v1'),
      );
    });

    test('Dio preserves the version prefix for an explicit device URL', () {
      final options = Options(method: 'POST').compose(
        BaseOptions(baseUrl: deviceBaseUrl),
        ApiConstants.loginPath,
      );
      expect(
        options.uri.toString(),
        equals('$deviceBaseUrl/auth/login'),
      );
    });

    test('resolves full login endpoint correctly for Android emulator', () {
      const emulatorLoginUrl =
          '${ApiConstants.emulatorBaseUrl}${ApiConstants.loginPath}';
      expect(
        emulatorLoginUrl,
        equals('http://10.0.2.2:3000/api/v1/auth/login'),
      );
    });

    test('resolves route paths matching backend API specification', () {
      expect(ApiConstants.registerPath, equals('/auth/register'));
      expect(ApiConstants.loginPath, equals('/auth/login'));
      expect(ApiConstants.refreshPath, equals('/auth/refresh'));
      expect(ApiConstants.logoutPath, equals('/auth/logout'));
      expect(ApiConstants.logoutAllPath, equals('/auth/logout-all'));
      expect(ApiConstants.userMePath, equals('/users/me'));
      expect(ApiConstants.historyPath, equals('/users/me/history'));
      expect(ApiConstants.explainPath, equals('/explain'));
      expect(ApiConstants.reportsPath, equals('/reports'));
    });

    test('baseUrl alias matches defaultBaseUrl', () {
      if (explicitUrl.isEmpty &&
          !kIsWeb &&
          defaultTargetPlatform == TargetPlatform.android &&
          physical) {
        expect(() => ApiConstants.baseUrl, throwsStateError);
        expect(() => ApiConstants.defaultBaseUrl, throwsStateError);
      } else {
        expect(ApiConstants.baseUrl, equals(ApiConstants.defaultBaseUrl));
      }
    });

    test('DioClient respects physical device base URL override', () {
      final mockStorage = _MockSecureStorageService();
      final dio = DioClient.create(
        secureStorageService: mockStorage,
        baseUrl: deviceBaseUrl,
      );

      expect(dio.options.baseUrl, equals(deviceBaseUrl));
    });

    test('DioClient respects emulator base URL override', () {
      final mockStorage = _MockSecureStorageService();
      final dio = DioClient.create(
        secureStorageService: mockStorage,
        baseUrl: ApiConstants.emulatorBaseUrl,
      );

      expect(dio.options.baseUrl, equals('http://10.0.2.2:3000/api/v1'));
    });

    for (final platform in TargetPlatform.values) {
      test('resolves compile-time configuration on ${platform.name}', () {
        debugDefaultTargetPlatformOverride = platform;
        if (explicitUrl.isNotEmpty) {
          expect(ApiConstants.baseUrl, explicitUrl);
        } else if (!kIsWeb && platform == TargetPlatform.android && physical) {
          expect(() => ApiConstants.baseUrl, throwsStateError);
        } else {
          expect(
            ApiConstants.baseUrl,
            !kIsWeb && platform == TargetPlatform.android
                ? ApiConstants.emulatorBaseUrl
                : ApiConstants.localhostBaseUrl,
          );
        }
      });
    }
  });
}
