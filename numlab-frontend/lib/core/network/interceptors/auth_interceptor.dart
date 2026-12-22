import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:numlab_frontend/core/constants/api_constants.dart';
import 'package:numlab_frontend/core/storage/secure_storage_service.dart';
import 'package:numlab_frontend/features/auth/data/models/token_model.dart';

/// Injects credentials and shares one refresh per local session.
class AuthInterceptor extends Interceptor {
  AuthInterceptor({
    required SecureStorageService secureStorageService,
    Dio? refreshDio,
    Dio? retryDio,
    Future<TokenModel> Function(String refreshToken)? refreshHandler,
    void Function()? onSessionRevoked,
    Uri? apiUri,
  }) : _storage = secureStorageService,
       _refreshDio = refreshDio,
       _retryDio = retryDio,
       _refreshHandler = refreshHandler,
       _onSessionRevoked = onSessionRevoked,
       _apiUri = apiUri;

  final SecureStorageService _storage;
  final Dio? _refreshDio;
  final Dio? _retryDio;
  final Future<TokenModel> Function(String refreshToken)? _refreshHandler;
  final void Function()? _onSessionRevoked;
  final Uri? _apiUri;
  Future<String?>? _inFlightRefresh;
  var _generation = 0;
  var _sessionRevoked = false;

  static const _generationKey = 'numlab_auth_generation';
  static const _managedKey = 'numlab_auth_managed';
  static const retryCountExtraKey = 'numlab_auth_retry_count';

  Dio get _refreshClient =>
      _refreshDio ??
      Dio(
        BaseOptions(
          baseUrl: ApiConstants.defaultBaseUrl,
          connectTimeout: ApiConstants.connectTimeout,
          receiveTimeout: ApiConstants.receiveTimeout,
          sendTimeout: ApiConstants.sendTimeout,
          followRedirects: false,
        ),
      );

  /// Invalidates outstanding operations when the local session changes.
  void invalidateSession() {
    _generation++;
    _inFlightRefresh = null;
  }

  void resetSession() {
    invalidateSession();
    _sessionRevoked = false;
  }

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (!_isApiRequest(options) || _isPublicAuth(options)) {
      return handler.next(options);
    }

    final generation = options.extra[_generationKey] as int? ?? _generation;
    final accessToken = _sessionRevoked
        ? null
        : await _storage.getAccessToken();
    if (generation != _generation) return handler.reject(_stale(options));

    options.extra[_generationKey] = generation;
    if (!options.headers.containsKey(ApiConstants.authHeader) &&
        accessToken != null &&
        accessToken.isNotEmpty) {
      options.headers[ApiConstants.authHeader] =
          '${ApiConstants.bearerPrefix}$accessToken';
    }
    final bearer = _bearerToken(options);
    options.extra[_managedKey] = bearer != null && bearer == accessToken;
    return handler.next(options);
  }

  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    final options = response.requestOptions;
    final generation = options.extra[_generationKey];
    if (generation != null && generation != _generation) {
      return handler.reject(_stale(options));
    }
    handler.next(response);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final request = err.requestOptions;
    if (!_isApiRequest(request) ||
        _isPublicAuth(request) ||
        err.response?.statusCode != 401 ||
        _sessionRevoked) {
      return handler.next(err);
    }
    final generation = request.extra[_generationKey] as int? ?? _generation;
    final requestToken = _bearerToken(request);
    if (requestToken == null ||
        generation != _generation ||
        request.extra[_managedKey] == false) {
      return handler.next(err);
    }

    try {
      final storedToken = await _storage.getAccessToken();
      if (generation != _generation || _sessionRevoked) {
        return handler.next(err);
      }

      final code = _errorCode(err);
      if (const {
            'TOKEN_REVOKED',
            'INVALID_TOKEN',
            'UNAUTHORIZED',
          }.contains(code) &&
          storedToken == requestToken) {
        await _endSession(generation);
        return handler.next(err);
      }
      if (code != 'TOKEN_EXPIRED' ||
          request.extra[retryCountExtraKey] == 1 ||
          storedToken == null) {
        return handler.next(err);
      }

      String? token;
      if (storedToken != requestToken) {
        // Only a request dispatched under this session may use its rotated JWT.
        if (request.extra[_managedKey] == true &&
            _matchesSession(requestToken, storedToken)) {
          token = storedToken;
        }
      } else {
        token = await _refreshOnce(generation, requestToken);
      }
      if (token == null ||
          generation != _generation ||
          _sessionRevoked ||
          (request.cancelToken?.isCancelled ?? false)) {
        return handler.next(err);
      }

      final replay = request.copyWith(
        headers: {
          ...request.headers,
          ApiConstants.authHeader: '${ApiConstants.bearerPrefix}$token',
        },
        extra: {
          ...request.extra,
          _generationKey: generation,
          retryCountExtraKey: 1,
        },
      );
      final response = await (_retryDio ?? _refreshClient).fetch<dynamic>(
        replay,
      );
      if (generation != _generation) {
        return handler.reject(_stale(request));
      }
      return handler.resolve(response);
    } on DioException catch (failure) {
      return handler.next(failure);
    } on Object catch (failure) {
      return handler.next(
        DioException(requestOptions: request, error: failure),
      );
    }
  }

  Future<String?> _refreshOnce(int generation, String accessToken) async {
    final pending = _inFlightRefresh;
    if (pending != null) return pending;

    final refresh = _performRefresh(generation, accessToken);
    _inFlightRefresh = refresh;
    try {
      return await refresh;
    } finally {
      if (identical(refresh, _inFlightRefresh)) _inFlightRefresh = null;
    }
  }

  Future<String?> _performRefresh(int generation, String accessToken) async {
    final refreshToken = await _storage.getRefreshToken();
    if (generation != _generation) return null;
    if (refreshToken == null || refreshToken.isEmpty) {
      await _endSession(generation);
      return null;
    }
    if (!_matchesSession(accessToken, refreshToken, checkSessionId: false)) {
      await _endSession(generation);
      return null;
    }

    final TokenModel tokens;
    try {
      final refreshHandler = _refreshHandler;
      if (refreshHandler != null) {
        tokens = await refreshHandler(refreshToken);
      } else {
        final response = await _refreshClient.post<Map<String, dynamic>>(
          ApiConstants.refreshPath,
          data: {'refreshToken': refreshToken},
        );
        final data = response.data?['data'];
        if (data is! Map<String, dynamic> ||
            data['tokens'] is! Map<String, dynamic>) {
          throw const FormatException('Invalid refresh response envelope');
        }
        tokens = TokenModel.fromJson(data['tokens'] as Map<String, dynamic>);
      }
    } on DioException catch (error) {
      if (const {400, 401, 403}.contains(error.response?.statusCode)) {
        final current = await _storage.getAccessToken();
        if (current == accessToken) await _endSession(generation);
        return null;
      }
      rethrow;
    }
    final current = await _storage.getAccessToken();
    if (generation != _generation ||
        _sessionRevoked ||
        current != accessToken) {
      return null;
    }
    if (!_matchesSession(accessToken, tokens.accessToken)) {
      await _endSession(generation);
      return null;
    }
    await _storage.saveTokens(
      accessToken: tokens.accessToken,
      refreshToken: tokens.refreshToken,
    );
    return tokens.accessToken;
  }

  Future<void> _endSession(int generation) async {
    if (_sessionRevoked || generation != _generation) return;
    _sessionRevoked = true;
    invalidateSession();
    final revokedGeneration = _generation;
    await _storage.clearTokens();
    if (revokedGeneration == _generation) _onSessionRevoked?.call();
  }

  bool _isApiRequest(RequestOptions options) {
    final api = _apiUri;
    if (api == null) return true;
    final uri = options.uri;
    final path = api.path.replaceFirst(RegExp(r'/$'), '');
    return uri.scheme == api.scheme &&
        uri.host == api.host &&
        uri.port == api.port &&
        (uri.path == path || uri.path.startsWith('$path/'));
  }

  bool _isPublicAuth(RequestOptions options) =>
      _matchesPath(options, ApiConstants.loginPath) ||
      _matchesPath(options, ApiConstants.registerPath) ||
      _matchesPath(options, ApiConstants.logoutPath) ||
      _matchesPath(options, ApiConstants.refreshPath);

  bool _matchesPath(RequestOptions options, String path) =>
      options.uri.path.endsWith(path);

  String? _errorCode(DioException err) {
    final data = err.response?.data;
    final error = data is Map ? data['error'] : null;
    final code = error is Map ? error['code'] : error;
    return code is String ? code : null;
  }

  String? _bearerToken(RequestOptions options) {
    final authorization = options.headers[ApiConstants.authHeader];
    if (authorization is String &&
        authorization.startsWith(ApiConstants.bearerPrefix)) {
      return authorization.substring(ApiConstants.bearerPrefix.length);
    }
    return null;
  }

  // The server verifies signatures. Comparing identities here prevents a
  // replay from crossing accounts if legacy keys or another tab change tokens.
  bool _matchesSession(
    String access,
    String candidate, {
    bool checkSessionId = true,
  }) {
    final previous = _jwtClaims(access);
    if (previous == null) return true;
    final next = _jwtClaims(candidate);
    return next != null &&
        next['sub'] == previous['sub'] &&
        (!checkSessionId ||
            previous['sid'] == null ||
            next['sid'] == previous['sid']);
  }

  Map<String, dynamic>? _jwtClaims(String token) {
    final parts = token.split('.');
    if (parts.length != 3) return null;
    try {
      final bytes = base64Url.decode(base64Url.normalize(parts[1]));
      final claims = jsonDecode(utf8.decode(bytes));
      return claims is Map<String, dynamic> && claims['sub'] is String
          ? claims
          : null;
    } on FormatException {
      return null;
    }
  }

  DioException _stale(RequestOptions options) => DioException(
    requestOptions: options,
    type: DioExceptionType.cancel,
    message: 'Authentication session changed',
  );
}
