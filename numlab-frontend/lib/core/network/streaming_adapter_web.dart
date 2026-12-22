import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:dio/dio.dart';

@JS('fetch')
external JSPromise<_FetchResponse> _fetch(JSString url, _FetchOptions options);

extension type _FetchOptions._(JSObject _) implements JSObject {
  external factory _FetchOptions({
    required String method,
    required JSObject headers,
    required JSUint8Array body,
    required JSObject signal,
  });
}
extension type _FetchResponse._(JSObject _) implements JSObject {
  external int get status;
  external String get statusText;
  external _FetchHeaders get headers;
  external _FetchBody? get body;
}
extension type _FetchHeaders._(JSObject _) implements JSObject {
  external void forEach(JSFunction callback);
}
extension type _FetchBody._(JSObject _) implements JSObject {
  external _FetchReader getReader();
}
extension type _FetchReader._(JSObject _) implements JSObject {
  external JSPromise<_FetchRead> read();
}
extension type _FetchRead._(JSObject _) implements JSObject {
  external bool get done;
  external JSUint8Array? get value;
}
@JS('AbortController')
extension type _FetchAbort._(JSObject _) implements JSObject {
  external factory _FetchAbort();
  external JSObject get signal;
  external void abort();
}

HttpClientAdapter withStreaming(HttpClientAdapter adapter) =>
    _StreamingAdapter(adapter);

/// Browser XHR buffers ResponseType.stream. Fetch exposes actual response chunks.
/// Wrapping the existing adapter preserves Dio auth, refresh replay and errors.
class _StreamingAdapter implements HttpClientAdapter {
  _StreamingAdapter(this.delegate);
  final HttpClientAdapter delegate;
  final Set<_FetchAbort> _active = {};

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (options.responseType != ResponseType.stream ||
        !options.path.endsWith('/explain/stream')) {
      return delegate.fetch(options, requestStream, cancelFuture);
    }
    final abort = _FetchAbort();
    _active.add(abort);
    unawaited(cancelFuture?.then((_) => abort.abort()));
    try {
      final body = BytesBuilder(copy: false);
      if (requestStream != null) {
        await requestStream.forEach(body.add);
      }
      final request = _fetch(
        options.uri.toString().toJS,
        _FetchOptions(
          method: options.method,
          headers:
              {
                    for (final header in options.headers.entries)
                      header.key: '${header.value}',
                  }.jsify()!
                  as JSObject,
          body: body.takeBytes().toJS,
          signal: abort.signal,
        ),
      ).toDart;
      final response = options.connectTimeout == null
          ? await request
          : await request.timeout(
              options.connectTimeout!,
              onTimeout: () {
                abort.abort();
                throw DioException.connectionTimeout(
                  timeout: options.connectTimeout!,
                  requestOptions: options,
                );
              },
            );
      final headers = <String, List<String>>{};
      response.headers.forEach(
        ((JSString value, JSString key) {
          headers[key.toDart] = [value.toDart];
        }).toJS,
      );
      final reader = response.body?.getReader();
      late StreamController<Uint8List> controller;
      controller = StreamController<Uint8List>(
        // External JS interop members cannot be torn off.
        // ignore: unnecessary_lambdas
        onCancel: () => abort.abort(),
        onListen: () async {
          try {
            if (reader != null) {
              while (true) {
                final result = await reader.read().toDart;
                if (result.done) break;
                if (result.value case final bytes?) {
                  controller.add(bytes.toDart);
                }
              }
            }
          } on Object catch (error, stack) {
            controller.addError(
              DioException.connectionError(
                requestOptions: options,
                reason: 'The explanation connection was interrupted.',
                error: error,
              ),
              stack,
            );
          } finally {
            _active.remove(abort);
            unawaited(controller.close());
          }
        },
      );
      return ResponseBody(
        controller.stream,
        response.status,
        headers: headers,
        statusMessage: response.statusText,
      );
    } on DioException {
      _active.remove(abort);
      rethrow;
    } on Object catch (error) {
      _active.remove(abort);
      throw DioException.connectionError(
        requestOptions: options,
        reason: 'Unable to connect to the explanation service.',
        error: error,
      );
    }
  }

  @override
  void close({bool force = false}) {
    for (final abort in _active) {
      abort.abort();
    }
    _active.clear();
    delegate.close(force: force);
  }
}
