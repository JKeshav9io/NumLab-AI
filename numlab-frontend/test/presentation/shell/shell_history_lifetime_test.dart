import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:numlab_frontend/app.dart';
import 'package:numlab_frontend/core/error/failures.dart';
import 'package:numlab_frontend/core/router/app_router.dart';
import 'package:numlab_frontend/features/auth/presentation/bloc/bloc.dart';
import 'package:numlab_frontend/features/history/domain/entities/entities.dart';
import 'package:numlab_frontend/features/history/domain/repositories/history_repository.dart';
import 'package:numlab_frontend/features/history/domain/usecases/usecases.dart';
import 'package:numlab_frontend/features/history/presentation/bloc/bloc.dart';
import 'package:numlab_frontend/features/reports/domain/entities/pdf_report.dart';
import 'package:numlab_frontend/features/reports/domain/usecases/generate_report_use_case.dart';
import 'package:numlab_frontend/features/reports/presentation/bloc/bloc.dart';
import 'package:numlab_frontend/features/reports/presentation/bloc/report_delivery_bloc.dart';
import 'package:numlab_frontend/features/reports/presentation/pages/report_preview_page.dart';
import 'package:numlab_frontend/features/reports/presentation/services/report_delivery.dart';
import 'package:numlab_frontend/features/reports/presentation/services/report_preview_renderer.dart';
import 'package:numlab_frontend/injection_container.dart';

import '../../support/phase_two_support.dart';

const _runId = '550e8400-e29b-41d4-a716-446655440000';

class _HistoryRepository implements HistoryRepository {
  int lists = 0;
  int details = 0;
  Future<Either<Failure, PaginatedHistory>>? listing;
  final run = HistoryRun(
    id: _runId,
    userId: shellTestUser.id,
    method: 'root/bisection',
    createdAt: DateTime(2026),
    outputPayload: const {
      'finalAnswer': {'root': 2},
    },
  );
  @override
  Future<Either<Failure, PaginatedHistory>> getHistory({
    int limit = 20,
    int offset = 0,
  }) {
    lists++;
    // Model a request completing on a later event turn, like the network layer.
    return listing ??
        Future.delayed(
          Duration.zero,
          () => Right(
            PaginatedHistory(
              runs: [run],
              pagination: const Pagination(
                total: 1,
                limit: 20,
                offset: 0,
                hasMore: false,
              ),
            ),
          ),
        );
  }

  @override
  Future<Either<Failure, HistoryRun>> getRunById(String runId) async {
    details++;
    expect(runId, _runId);
    return Right(run);
  }
}

class _GenerateReport extends Fake implements GenerateReportUseCase {
  int calls = 0;
  final report = PdfReport(bytes: const [1, 2, 3], filename: 'server.pdf');
  @override
  Future<Either<Failure, PdfReport>> call(String runId) async {
    expect(runId, _runId);
    calls++;
    return Right(report);
  }
}

class _Delivery implements ReportDelivery {
  @override
  Future<ReportDeliveryOutcome> save(PdfReport report) async =>
      ReportDeliveryOutcome.saved;
}

class _Renderer implements ReportPreviewRenderer {
  @override
  Widget build(
    BuildContext context, {
    required String runId,
    required PdfReport report,
  }) => const Text('Rendered original PDF');
}

void main() {
  late _HistoryRepository repository;
  late _GenerateReport generate;
  late ShellTestAuth auth;
  late AppRouter router;
  late List<HistoryBloc> histories;
  late List<ReportBloc> reports;

  setUp(() async {
    await sl.reset();
    repository = _HistoryRepository();
    generate = _GenerateReport();
    histories = [];
    reports = [];
    auth = ShellTestAuth(AuthAuthenticated(user: shellTestUser));
    sl
      ..registerSingleton<AuthBloc>(auth)
      ..registerFactory<HistoryBloc>(() {
        final bloc = HistoryBloc(
          getHistoryRunsUseCase: GetHistoryRunsUseCase(repository),
          getHistoryRunByIdUseCase: GetHistoryRunByIdUseCase(repository),
        );
        histories.add(bloc);
        return bloc;
      })
      ..registerFactory<ReportBloc>(() {
        final bloc = ReportBloc(generateReportUseCase: generate);
        reports.add(bloc);
        return bloc;
      })
      ..registerFactory<ReportDeliveryBloc>(
        () => ReportDeliveryBloc(delivery: _Delivery()),
      )
      ..registerSingleton<ReportPreviewRenderer>(_Renderer());
  });

  Future<void> launch(WidgetTester tester, String path) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    router = AppRouter(authBloc: auth, initialLocation: path);
    sl.registerSingleton<AppRouter>(router);
    await tester.pumpWidget(const NumLabApp());
    await tester.pump();
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      router.dispose();
      for (final bloc in histories) {
        if (!bloc.isClosed) await tester.runAsync(bloc.close);
      }
      for (final bloc in reports) {
        if (!bloc.isClosed) await tester.runAsync(bloc.close);
      }
      await auth.close();
      await sl.reset();
    });
  }

  Future<void> tap(WidgetTester tester, String key) async {
    final button = find.byKey(Key(key));
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
  }

  testWidgets(
    'shell preserves real History and borrowed PDF BLoCs across resize and pop',
    (tester) async {
      await launch(tester, AppRoutes.historyDetail(_runId));
      await tester.pumpAndSettle();
      expect(histories.length, 2); // Existing list and detail route ownership.
      expect(repository.lists, 1);
      expect(repository.details, 1);
      await tap(tester, 'report_generate_button');
      final source = reports.single;
      final result = source.state as ReportSuccess;
      await tap(tester, 'report_preview_button');
      expect(find.text('Rendered original PDF'), findsOneWidget);
      expect(
        tester
            .widget<ReportPreviewPage>(find.byType(ReportPreviewPage))
            .session!
            .bloc,
        same(source),
      );
      tester.view.physicalSize = const Size(1280, 900);
      await tester.pumpAndSettle();
      tester.view.physicalSize = const Size(390, 844);
      await tester.pumpAndSettle();
      expect(histories.length, 2);
      expect(reports, [source]);
      expect(repository.lists, 1);
      expect(repository.details, 1);
      expect(generate.calls, 1);
      expect((source.state as ReportSuccess).report, same(result.report));
      expect(histories.every((bloc) => !bloc.isClosed), isTrue);
      expect(source.isClosed, isFalse);
      await tap(tester, 'report_preview_back');
      expect(
        router.router.routeInformationProvider.value.uri.path,
        AppRoutes.historyDetail(_runId),
      );
      expect(source.isClosed, isFalse);
      expect(find.byKey(const Key('report_preview_button')), findsOneWidget);
      router.router.go('/');
      await tester.pumpAndSettle();
      expect(source.isClosed, isTrue);
      expect(histories.take(2).every((bloc) => bloc.isClosed), isTrue);
      expect(histories, hasLength(3));
      expect(histories.last.isClosed, isFalse); // Home owns a separate reader.
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      expect(histories.every((bloc) => bloc.isClosed), isTrue);
      expect(generate.calls, 1);
    },
  );

  testWidgets(
    'shell retains an in-flight History request, error, retry and empty state',
    (tester) async {
      final pending = Completer<Either<Failure, PaginatedHistory>>();
      repository.listing = pending.future;
      await launch(tester, AppRoutes.history);
      expect(
        find.byKey(const Key('history_loading_indicator')),
        findsOneWidget,
      );
      tester.view.physicalSize = const Size(1280, 900);
      await tester.pump(const Duration(milliseconds: 200));
      expect(repository.lists, 1);
      expect(histories.length, 1);
      pending.complete(
        const Left(ServerFailure(message: 'History request failed')),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('history_error_view')), findsOneWidget);
      expect(find.text('History request failed'), findsOneWidget);
      repository.listing = Future.value(
        const Right(
          PaginatedHistory(
            runs: [],
            pagination: Pagination(
              total: 0,
              limit: 20,
              offset: 0,
              hasMore: false,
            ),
          ),
        ),
      );
      await tap(tester, 'history_retry_button');
      expect(repository.lists, 2);
      expect(histories.length, 1);
      expect(histories.single.state, isA<HistoryLoaded>());
      expect((histories.single.state as HistoryLoaded).runs, isEmpty);
      expect(find.byKey(const Key('history_error_view')), findsNothing);
      expect(histories.single.isClosed, isFalse);
    },
  );
}
