import 'package:flutter/foundation.dart';

/// Centralized API and Network Constants.
///
/// Base URL resolution:
/// 1. Reads `--dart-define=API_BASE_URL=...` at compile time
///    (or `.env` when passed via `--dart-define-from-file=.env`).
/// Release builds require an explicit HTTPS API URL.
/// 2. Development reads `--dart-define=API_HOST=...` or `--dart-define=HOST_IP=...`.
/// 3. If `--dart-define=IS_PHYSICAL_DEVICE=true` or `--dart-define=PHYSICAL_DEVICE=true` is set on Android,
///    requires an explicit URL or host; LAN addresses change with DHCP.
/// 4. If omitted, falls back dynamically:
///    - Android emulator loopback: `http://10.0.2.2:3000/api/v1`
///    - Web / Desktop / iOS Simulator: `http://localhost:3000/api/v1`
abstract final class ApiConstants {
  // Compile-time environment variable overrides
  static const String _envBaseUrl = String.fromEnvironment('API_BASE_URL');
  static const _releaseEndpoint = _ReleaseEndpoint(_envBaseUrl);
  static const String _envHost = String.fromEnvironment('API_HOST');
  static const String _envHostIp = String.fromEnvironment('HOST_IP');
  static const bool _isPhysicalDevice = bool.fromEnvironment(
    'IS_PHYSICAL_DEVICE',
  );
  static const bool _isPhysical = bool.fromEnvironment('PHYSICAL_DEVICE');

  // Network Host & Port Constants
  static const String emulatorHost = '10.0.2.2';
  static const String localhostHost = 'localhost';
  static const int defaultPort = 3000;
  static const String apiPrefix = '/api/v1';

  // Standard Environment URLs
  static const String emulatorBaseUrl =
      'http://$emulatorHost:$defaultPort$apiPrefix';
  static const String localhostBaseUrl =
      'http://$localhostHost:$defaultPort$apiPrefix';

  /// Primary Base URL getter used across network client configurations.
  static String get defaultBaseUrl {
    if (kReleaseMode) return validateReleaseBaseUrl(_releaseEndpoint.value);
    if (_envBaseUrl.isNotEmpty) {
      return _envBaseUrl;
    }

    if (_envHost.isNotEmpty) {
      return 'http://$_envHost:$defaultPort$apiPrefix';
    }

    if (_envHostIp.isNotEmpty) {
      return 'http://$_envHostIp:$defaultPort$apiPrefix';
    }

    // Smart developer fallbacks:
    if (kIsWeb) {
      return localhostBaseUrl;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        if (_isPhysicalDevice || _isPhysical) {
          throw StateError(
            'Physical Android devices require API_BASE_URL or API_HOST. '
            'Use the PC Wi-Fi IPv4 address and '
            '--dart-define-from-file=.env, then fully restart the app.',
          );
        }
        // Android emulator loopback to host machine
        return emulatorBaseUrl;
      case TargetPlatform.iOS:
      case TargetPlatform.windows:
      case TargetPlatform.macOS:
      case TargetPlatform.linux:
      case TargetPlatform.fuchsia:
        return localhostBaseUrl;
    }
  }

  /// Validates the endpoint before a release client starts making requests.
  static String validateReleaseBaseUrl(String value) {
    final uri = Uri.tryParse(value);
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host.isEmpty ||
        value.contains(RegExp(r'[@\s\\]')) ||
        uri.hasQuery ||
        uri.hasFragment ||
        (uri.hasPort && (uri.port < 1 || uri.port > 65535)) ||
        (uri.path != apiPrefix && uri.path != '$apiPrefix/') ||
        const {
          'localhost',
          'localhost.',
          '127.0.0.1',
          '::1',
          '0.0.0.0',
          emulatorHost,
        }.contains(uri.host)) {
      throw StateError(
        'Release API_BASE_URL must be an explicit HTTPS URL ending in /api/v1.',
      );
    }
    return uri.replace(path: apiPrefix).toString();
  }

  /// Alias for [defaultBaseUrl] aligning with codebase conventions.
  static String get baseUrl => defaultBaseUrl;

  // Network Timeouts
  static const Duration connectTimeout = Duration(seconds: 15);
  static const Duration receiveTimeout = Duration(seconds: 15);
  static const Duration sendTimeout = Duration(seconds: 15);

  /// Allows three 15s provider attempts, 900ms backoff, and server overhead.
  static const Duration explanationReceiveTimeout = Duration(seconds: 60);

  // Common Headers
  static const String authHeader = 'Authorization';
  static const String bearerPrefix = 'Bearer ';

  // Route paths
  static const String registerPath = '/auth/register';
  static const String loginPath = '/auth/login';
  static const String refreshPath = '/auth/refresh';
  static const String logoutPath = '/auth/logout';
  static const String logoutAllPath = '/auth/logout-all';
  static const String userMePath = '/users/me';
  static const String historyPath = '/users/me/history';
  static const String explainPath = '/explain';
  static const String reportsPath = '/reports';
}

class _ReleaseEndpoint {
  const _ReleaseEndpoint(this.value)
    : assert(
        !kReleaseMode || value != '',
        'Release builds require API_BASE_URL',
      );

  final String value;
}
