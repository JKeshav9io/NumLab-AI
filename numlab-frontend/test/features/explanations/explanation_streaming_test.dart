import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:numlab_frontend/core/theme/theme.dart';
import 'package:numlab_frontend/features/explanations/data/datasources/explanation_remote_data_source.dart';
import 'package:numlab_frontend/features/explanations/data/repositories/explanation_repository_impl.dart';
import 'package:numlab_frontend/features/explanations/domain/entities/explanation_update.dart';
import 'package:numlab_frontend/features/explanations/domain/usecases/explain_use_case.dart';
import 'package:numlab_frontend/features/explanations/presentation/bloc/bloc.dart';
import 'package:numlab_frontend/features/explanations/presentation/widgets/ai_explanation_view.dart';
import 'package:numlab_frontend/features/solvers/domain/entities/solver_result.dart';
import 'package:numlab_frontend/features/solvers/presentation/bloc/bloc.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/workspace/solver_workspace_views.dart';
import 'package:numlab_frontend/shared/widgets/math/math_expression.dart';

class _Adapter implements HttpClientAdapter {
  final bytes = StreamController<Uint8List>();
  int requests = 0;
  final started = Completer<void>();
  bool cancelled = false;
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests++;
    if (!started.isCompleted) started.complete();
    unawaited(
      cancelFuture?.then((_) {
        cancelled = true;
      }),
    );
    return ResponseBody(
      bytes.stream,
      200,
      headers: {
        'content-type': ['text/event-stream'],
      },
    );
  }

  void send(String event, Object data) => bytes.add(
    Uint8List.fromList(
      utf8.encode('event: $event\r\ndata: ${jsonEncode(data)}\r\n\r\n'),
    ),
  );
  @override
  void close({bool force = false}) {
    unawaited(bytes.close());
  }
}

const _result = SolverResult(
  method: 'Bisection Method',
  status: 'converged',
  finalAnswer: {'root': .5},
);

class _Form extends Fake implements SolverFormBloc {
  @override
  SolverFormState get state => const SolverFormState(result: _result);
  @override
  Stream<SolverFormState> get stream => const Stream.empty();
}

Future<void> _flush(WidgetTester tester) async {
  for (var frame = 0; frame < 12; frame++) {
    await tester.pump(const Duration(milliseconds: 1));
  }
}

void main() {
  late Dio dio;
  late _Adapter adapter;
  late ExplanationRemoteDataSourceImpl remote;
  setUp(() {
    adapter = _Adapter();
    dio = Dio(BaseOptions(baseUrl: 'http://localhost/api/v1'))
      ..httpClientAdapter = adapter;
    remote = ExplanationRemoteDataSourceImpl(dio: dio);
  });
  tearDown(() => dio.close(force: true));

  test(
    'SSE parser emits progressive UTF-8 deltas before explicit completion',
    () async {
      final updates = <ExplanationUpdate>[];
      final subscription = remote.stream(payload: {}).listen(updates.add);
      addTearDown(subscription.cancel);
      await adapter.started.future;
      final bytes = utf8.encode(
        'event: delta\r\ndata: ${jsonEncode({'text': 'α + β'})}\r\n\r\n',
      );
      for (final byte in bytes) {
        adapter.bytes.add(Uint8List.fromList([byte]));
      }
      await pumpEventQueue();
      expect(updates.map((value) => value.text), ['α + β']);
      expect(updates.single.isComplete, isFalse);
      adapter.send('complete', {'explanation': 'α + β', 'focus': 'steps'});
      await subscription.asFuture<void>();
      expect(updates.last.result!.explanation, 'α + β');
      expect(adapter.requests, 1);
    },
  );

  test('premature EOF is a failure, not a completed explanation', () async {
    final future = remote.stream(payload: {}).toList();
    await adapter.started.future;
    adapter.send('delta', {'text': 'Partial'});
    await adapter.bytes.close();
    await expectLater(future, throwsA(isA<FormatException>()));
  });

  test('cancelling a subscription cancels its HTTP request', () async {
    final subscription = remote.stream(payload: {}).listen((_) {});
    await adapter.started.future;
    await subscription.cancel();
    await pumpEventQueue();
    expect(adapter.cancelled, isTrue);
  });

  for (final dark in [false, true]) {
    testWidgets(
      'streamed mathematics, skeleton, completion and single flight at 320px ${dark ? 'dark' : 'light'}',
      (tester) async {
        tester.view.physicalSize = const Size(320, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final bloc = ExplanationBloc(
          explainUseCase: ExplainUseCase(
            ExplanationRepositoryImpl(remoteDataSource: remote),
          ),
        );
        addTearDown(bloc.close);
        await tester.pumpWidget(
          MaterialApp(
            theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(320, 900),
                textScaler: TextScaler.linear(3),
                disableAnimations: true,
              ),
              child: Scaffold(
                body: SingleChildScrollView(
                  child: AiExplanationView(
                    result: _result,
                    explanationBloc: bloc,
                    workspaceStyle: true,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.ensureVisible(
          find.byKey(const Key('explain_with_ai_button')),
        );
        await tester.tap(find.byKey(const Key('explain_with_ai_button')));
        await _flush(tester);
        expect(find.byKey(const Key('explanation_skeleton')), findsOneWidget);
        bloc.add(const ExplanationRequested(solverResult: _result));
        await _flush(tester);
        expect(adapter.requests, 1);
        adapter.send('delta', {'text': r'Value: \(x=\frac{1}'});
        await _flush(tester);
        expect(find.text('Equation arriving...'), findsOneWidget);
        expect(find.byKey(const Key('explanation_skeleton')), findsNothing);
        adapter.send('delta', {'text': r'{2}\)'});
        await _flush(tester);
        expect(find.byType(MathExpression), findsOneWidget);
        expect(tester.takeException(), isNull);
        adapter.send('complete', {'explanation': r'Value: \(x=\frac{1}{2}\)'});
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('explanation_complete_message')),
          findsOneWidget,
        );
        expect(bloc.state, isA<ExplanationSuccess>());
        expect(adapter.requests, 1);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('tab switches retain an active stream without another request', (
    tester,
  ) async {
    final bloc = ExplanationBloc(
      explainUseCase: ExplainUseCase(
        ExplanationRepositoryImpl(remoteDataSource: remote),
      ),
    );
    addTearDown(bloc.close);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: MultiBlocProvider(
          providers: [
            BlocProvider<ExplanationBloc>.value(value: bloc),
            BlocProvider<SolverFormBloc>.value(value: _Form()),
          ],
          child: const Scaffold(
            body: SolverWorkspaceViews(input: Text('Input values')),
          ),
        ),
      ),
    );
    await tester.tap(find.text('AI'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('explain_with_ai_button')));
    await _flush(tester);
    await tester.tap(find.text('Input'));
    await tester.pump();
    adapter.send('delta', {'text': 'First paragraph'});
    await _flush(tester);
    await tester.tap(find.text('AI'));
    await tester.pump();
    expect(find.text('First paragraph'), findsOneWidget);
    expect(adapter.requests, 1);
    adapter.send('complete', {'explanation': 'First paragraph'});
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('explanation_success_view')), findsOneWidget);
  });
}
