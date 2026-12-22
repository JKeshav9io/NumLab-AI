import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:logger/logger.dart';

/// Debug diagnostics use route categories and transport metadata only.
class DebugLoggingInterceptor extends Interceptor {
  DebugLoggingInterceptor({Logger? logger})
    : _logger = logger ?? Logger(printer: SimplePrinter());

  final Logger _logger;

  static const _methods = {'GET', 'HEAD', 'POST', 'PATCH', 'OPTIONS'};
  static const _routes = {
    'auth',
    'users',
    'solve',
    'explain',
    'reports',
    'health',
  };

  static String _requestLabel(RequestOptions options) {
    final segments = options.uri.pathSegments;
    final version = segments.indexOf('v1');
    final routeIndex = version < 0 ? 0 : version + 1;
    final route = segments.length > routeIndex ? segments[routeIndex] : '';
    final method = _methods.contains(options.method) ? options.method : 'OTHER';
    return '$method ${_routes.contains(route) ? route : 'unknown route'}';
  }

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    if (kDebugMode) _logger.d('--> ${_requestLabel(options)}');
    super.onRequest(options, handler);
  }

  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    if (kDebugMode) {
      _logger.i(
        '<-- ${response.statusCode} ${_requestLabel(response.requestOptions)}',
      );
    }
    super.onResponse(response, handler);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    if (kDebugMode) {
      final status = err.response?.statusCode;
      final summary =
          '<-- ERROR [$status] ${_requestLabel(err.requestOptions)} '
          '(${err.type.name})';
      if (status != null && status >= 400 && status < 500) {
        _logger.w(summary);
      } else {
        _logger.e(summary);
      }
    }
    super.onError(err, handler);
  }
}
