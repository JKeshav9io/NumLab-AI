import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:numlab_frontend/core/constants/api_constants.dart';
import 'package:numlab_frontend/features/explanations/data/models/ai_explanation_result_model.dart';
import 'package:numlab_frontend/features/explanations/domain/entities/explanation_update.dart';

/// Contract for remote AI explanation network communication.
// ignore: one_member_abstracts
abstract interface class ExplanationRemoteDataSource {
  /// Sends explanation request payload to POST /api/v1/explain.
  Future<AiExplanationResultModel> explain({
    required Map<String, dynamic> payload,
    String? accessToken,
  });
}

/// Implementation of [ExplanationRemoteDataSource] using [Dio].
// ignore: one_member_abstracts
abstract interface class StreamingExplanationRemoteDataSource {
  Stream<ExplanationUpdate> stream({
    required Map<String, dynamic> payload,
    String? accessToken,
  });
}

class ExplanationRemoteDataSourceImpl
    implements
        ExplanationRemoteDataSource,
        StreamingExplanationRemoteDataSource {
  const ExplanationRemoteDataSourceImpl({
    required Dio dio,
  }) : _dio = dio;

  final Dio _dio;

  @override
  Stream<ExplanationUpdate> stream({
    required Map<String, dynamic> payload,
    String? accessToken,
  }) {
    final cancelToken = CancelToken();
    StreamSubscription<String>? subscription;
    late StreamController<ExplanationUpdate> controller;
    var finished = false;
    void finish([Object? error, StackTrace? stack]) {
      if (finished) return;
      finished = true;
      if (error != null && !cancelToken.isCancelled) {
        controller.addError(
          error is FormatException
              ? const FormatException(
                  'The explanation was interrupted. Please retry.',
                )
              : error,
          stack,
        );
      }
      unawaited(controller.close());
      cancelToken.cancel();
      unawaited(subscription?.cancel());
    }

    controller = StreamController<ExplanationUpdate>(
      onCancel: () {
        finished = true;
        cancelToken.cancel();
        unawaited(subscription?.cancel());
      },
      onListen: () async {
        try {
          final response = await _dio.post<ResponseBody>(
            '${ApiConstants.explainPath}/stream',
            data: payload,
            cancelToken: cancelToken,
            options: _buildOptions(accessToken).copyWith(
              responseType: ResponseType.stream,
              headers: {
                ...?_buildOptions(accessToken).headers,
                'Accept': 'text/event-stream',
              },
            ),
          );
          if (finished) return;
          final body = response.data;
          if (body == null ||
              !(response.headers.value('content-type') ?? '').contains(
                'text/event-stream',
              )) {
            throw const FormatException('Unexpected explanation response');
          }
          var event = '';
          final data = <String>[];
          var size = 0;
          subscription = body.stream
              .map<List<int>>((bytes) => bytes)
              .transform(utf8.decoder)
              .transform(const LineSplitter())
              .listen(
                (line) {
                  if (finished) return;
                  try {
                    size += line.length;
                    if (size > 2 * 1024 * 1024) {
                      throw const FormatException('Explanation too large');
                    }
                    if (line.startsWith('event:')) {
                      event = line.substring(6).trim();
                    }
                    if (line.startsWith('data:')) {
                      data.add(line.substring(5).trimLeft());
                    }
                    if (line.isNotEmpty) return;
                    if (data.isEmpty) {
                      event = '';
                      return;
                    }
                    final value = jsonDecode(data.join('\n'));
                    data.clear();
                    if (value is! Map<String, dynamic>) {
                      throw const FormatException('Invalid explanation event');
                    }
                    switch (event) {
                      case 'delta':
                        final text = value['text'];
                        if (text is! String) {
                          throw const FormatException(
                            'Invalid explanation delta',
                          );
                        }
                        controller.add(ExplanationUpdate(text: text));
                      case 'complete':
                        if (value['explanation'] is! String ||
                            (value['explanation'] as String).trim().isEmpty) {
                          throw const FormatException('Empty explanation');
                        }
                        controller.add(
                          ExplanationUpdate(
                            result: AiExplanationResultModel.fromJson(
                              value,
                            ).toEntity(),
                          ),
                        );
                        finish();
                      case 'error':
                        throw DioException(
                          requestOptions: response.requestOptions,
                          type: DioExceptionType.badResponse,
                          response: Response<dynamic>(
                            requestOptions: response.requestOptions,
                            statusCode: value['code'] == 'RATE_LIMIT_EXCEEDED'
                                ? 429
                                : 502,
                            data: {'success': false, 'error': value},
                          ),
                        );
                    }
                    event = '';
                  } on Object catch (error, stack) {
                    finish(error, stack);
                  }
                },
                onError: finish,
                onDone: () {
                  if (!finished) {
                    finish(const FormatException('Incomplete explanation'));
                  }
                },
              );
        } on Object catch (error, stack) {
          finish(error, stack);
        }
      },
    );
    return controller.stream;
  }

  Options _buildOptions(String? accessToken) {
    return Options(
      receiveTimeout: ApiConstants.explanationReceiveTimeout,
      headers: {
        if (accessToken != null && accessToken.isNotEmpty)
          ApiConstants.authHeader: '${ApiConstants.bearerPrefix}$accessToken',
      },
    );
  }

  @override
  Future<AiExplanationResultModel> explain({
    required Map<String, dynamic> payload,
    String? accessToken,
  }) async {
    // Validate the envelope ourselves so a gateway's HTML/list response becomes
    // a recoverable response failure instead of a Dio generic-cast error.
    final response = await _dio.post<dynamic>(
      ApiConstants.explainPath,
      data: payload,
      options: _buildOptions(accessToken),
    );

    final body = response.data;
    if (body == null) {
      throw const FormatException(
        'Empty or malformed explanation response envelope from server',
      );
    }

    if (body is! Map<String, dynamic>) {
      throw const FormatException('Malformed AI explanation response.');
    }

    final data = body['data'];
    if (body['success'] != true ||
        data is! Map<String, dynamic> ||
        data['explanation'] is! String) {
      throw const FormatException('Malformed AI explanation response.');
    }

    return AiExplanationResultModel.fromJson(body);
  }
}
