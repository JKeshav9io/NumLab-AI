import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:logger/logger.dart';
import 'package:numlab_frontend/core/network/interceptors/logging_interceptor.dart';

void main() {
  for (final (route, category) in [
    ('/api/v1/solve/root/bisection', 'solve'),
    ('/api/v1/auth/refresh', 'auth'),
    ('/api/v1/explain/stream', 'explain'),
    ('/api/v1/users/me/history/secret-marker', 'users'),
    ('/api/v1/reports/secret-marker', 'reports'),
    ('/api/v1/secret-marker', 'unknown route'),
  ]) {
    test('logs safe transport metadata for $category', () async {
      final output = _RecordingOutput();
      final interceptor = DebugLoggingInterceptor(
        logger: Logger(
          filter: _AlwaysFilter(),
          output: output,
          printer: SimplePrinter(colors: false),
        ),
      );
      const marker = 'secret-marker';
      final options = RequestOptions(
        path: 'https://$marker:$marker@example.test$route?token=$marker',
        method: 'POST',
        headers: {
          'Authorization': 'Bearer $marker',
          'Cookie': marker,
          'X-API-Key': marker,
        },
        data: {
          'password': marker,
          'refreshToken': [marker],
          'jwt': marker,
        },
      );
      final response = Response<dynamic>(
        requestOptions: options,
        statusCode: 200,
        data: 'postgresql://user:$marker@internal/db',
      );
      interceptor
        ..onRequest(options, RequestInterceptorHandler())
        ..onResponse(response, ResponseInterceptorHandler());

      for (final status in [400, 502, null]) {
        final error = DioException(
          requestOptions: options,
          type: status == null
              ? DioExceptionType.receiveTimeout
              : DioExceptionType.badResponse,
          message: marker,
          error: StateError(marker),
          stackTrace: StackTrace.fromString(marker),
          response: status == null
              ? null
              : Response<dynamic>(
                  requestOptions: options,
                  statusCode: status,
                  statusMessage: marker,
                  data: {
                    'error': {'code': marker, 'message': marker},
                  },
                ),
        );
        final handler = _RecordingErrorHandler();
        interceptor.onError(error, handler);
        expect(handler.error, same(error));
      }

      expect(output.events.map((event) => event.level), [
        Level.debug,
        Level.info,
        Level.warning,
        Level.error,
        Level.error,
      ]);
      final text = output.events.expand((event) => event.lines).join('\n');
      expect(text, isNot(contains(marker)));
      expect(text, isNot(contains('example.test')));
      expect(text, contains('POST $category'));
      expect(text, contains('ERROR [502]'));
      expect(text, contains('receiveTimeout'));
    });
  }
}

class _RecordingOutput extends LogOutput {
  final List<OutputEvent> events = [];

  @override
  void output(OutputEvent event) => events.add(event);
}

class _AlwaysFilter extends LogFilter {
  @override
  bool shouldLog(LogEvent event) => true;
}

class _RecordingErrorHandler extends ErrorInterceptorHandler {
  DioException? error;

  @override
  void next(DioException err) => error = err;
}
