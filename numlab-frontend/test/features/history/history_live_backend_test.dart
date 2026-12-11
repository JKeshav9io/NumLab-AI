import 'dart:io';
import 'dart:ui' as ui;

import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:numlab_frontend/core/theme/theme.dart';
import 'package:numlab_frontend/features/history/data/datasources/history_remote_data_source.dart';
import 'package:numlab_frontend/features/history/data/repositories/history_repository_impl.dart';
import 'package:numlab_frontend/features/history/domain/usecases/usecases.dart';
import 'package:numlab_frontend/features/history/presentation/bloc/bloc.dart';
import 'package:numlab_frontend/features/history/presentation/pages/history_page.dart';

class LiveHttpOverrides extends HttpOverrides {}

void main() {
  const enabled = bool.fromEnvironment('LIVE_HISTORY');
  final blocs = <HistoryBloc>[];
  final dio = Dio(
    BaseOptions(
      baseUrl: const String.fromEnvironment(
        'LIVE_API_URL',
        defaultValue: 'http://localhost:3000/api/v1',
      ),
      connectTimeout: const Duration(seconds: 5),
      receiveTimeout: const Duration(seconds: 30),
    ),
  );
  tearDownAll(() async {
    for (final bloc in blocs) {
      await bloc.close();
    }
    dio.close(force: true);
  });
  test(
    'real history API: load, refresh, pagination, detail, empty and network recovery',
    () async {
      dio.httpClientAdapter = IOHttpClientAdapter(
        createHttpClient: () => LiveHttpOverrides().createHttpClient(null),
      );
      final stamp = DateTime.now().microsecondsSinceEpoch;
      Future<String> register(String suffix) async {
        final response = await dio.post<Map<String, dynamic>>(
          '/auth/register',
          data: {
            'email': 's07-$stamp-$suffix@example.com',
            'password': 'S07-Development-Only!$stamp',
          },
        );
        return ((response.data!['data'] as Map<String, dynamic>)['tokens']
                as Map<String, dynamic>)['accessToken']
            as String;
      }

      final populatedToken = await register('populated');
      final emptyToken = await register('empty');
      dio.options.headers['Authorization'] = 'Bearer $populatedToken';
      for (var i = 0; i < 21; i++) {
        await dio.post<dynamic>(
          '/solve/root/bisection',
          data: {
            'equation': 'x^2 - 2',
            'lowerBound': 0,
            'upperBound': 2,
            'maxIterations': i == 0 ? 1 : 100,
          },
        );
      }
      final repository = HistoryRepositoryImpl(
        remoteDataSource: HistoryRemoteDataSourceImpl(dio: dio),
      );
      HistoryBloc createBloc() => HistoryBloc(
        getHistoryRunsUseCase: GetHistoryRunsUseCase(repository),
        getHistoryRunByIdUseCase: GetHistoryRunByIdUseCase(repository),
      );
      Future<void> dispatch(HistoryBloc bloc, HistoryEvent event) async {
        final done = bloc.stream.firstWhere(
          (state) => state is HistoryLoaded || state is HistoryError,
        );
        bloc.add(event);
        await done.timeout(const Duration(seconds: 45));
      }

      final loaded = createBloc();
      blocs.add(loaded);
      await dispatch(loaded, const HistoryLoadRequested());
      expect(loaded.state.currentRuns.length, 20);
      expect(loaded.state.currentPagination!.hasMore, isTrue);
      await dispatch(loaded, const HistoryRefreshRequested());
      expect(loaded.state.currentRuns.length, 20);
      await dispatch(loaded, const HistoryLoadMoreRequested());
      expect(loaded.state.currentRuns.length, 21);
      expect(loaded.state.currentPagination!.hasMore, isFalse);
      expect(
        loaded.state.currentRuns.any(
          (run) => run.summaryPayload['status'] == 'max_iterations_reached',
        ),
        isTrue,
      );
      expect(
        (await repository.getRunById(
          loaded.state.currentRuns.first.id,
        )).isRight(),
        isTrue,
      );
      final originalUrl = dio.options.baseUrl;
      dio.options.baseUrl = 'http://127.0.0.1:1/api/v1';
      final error = createBloc();
      blocs.add(error);
      await dispatch(error, const HistoryLoadRequested());
      expect(error.state, isA<HistoryError>());
      await dispatch(loaded, const HistoryRefreshRequested());
      expect(loaded.state, isA<HistoryError>());
      dio.options.baseUrl = originalUrl;
      await dispatch(loaded, const HistoryRefreshRequested());
      expect(loaded.state, isA<HistoryLoaded>());
      dio.options.headers['Authorization'] = 'Bearer $emptyToken';
      final empty = createBloc();
      blocs.add(empty);
      await dispatch(empty, const HistoryLoadRequested());
      expect(empty.state, isA<HistoryLoaded>());
      expect(empty.state.currentRuns, isEmpty);
    },
    skip: !enabled,
    timeout: const Timeout(Duration(minutes: 4)),
  );

  testWidgets('real backend states render in light and dark', (tester) async {
    expect(
      blocs.length,
      3,
      reason: 'The preceding live API test must complete',
    );
    await tester.runAsync(() async {
      const directory =
          'D:/Tools/Flutter/flutter/bin/cache/artifacts/material_fonts';
      for (final entry in {
        'Roboto': 'roboto-regular.ttf',
        'MaterialIcons': 'materialicons-regular.otf',
      }.entries) {
        final file = File('$directory/${entry.value}');
        if (file.existsSync()) {
          await (FontLoader(
            entry.key,
          )..addFont(file.readAsBytes().then(ByteData.sublistView))).load();
        }
      }
    });
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final dark in [false, true]) {
      for (var i = 0; i < blocs.length; i++) {
        final key = GlobalKey();
        await tester.pumpWidget(
          RepaintBoundary(
            key: key,
            child: MaterialApp(
              theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
              home: HistoryPage(bloc: blocs[i]),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('History'), findsOneWidget);
        if (i == 1) expect(find.text('Failed to load history'), findsOneWidget);
        if (i == 2) expect(find.text('No calculations yet'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.runAsync(() async {
          final boundary =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final picture = await boundary.toImage();
          final bytes = await picture.toByteData(
            format: ui.ImageByteFormat.png,
          );
          final file = File(
            '.dart_tool/history-s07/${['loaded', 'error', 'empty'][i]}-$dark.png',
          );
          await file.parent.create(recursive: true);
          await file.writeAsBytes(bytes!.buffer.asUint8List());
          picture.dispose();
        });
        await tester.pumpWidget(const SizedBox.shrink());
      }
    }
  }, skip: !enabled);
}
