import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:numlab_frontend/core/error/failures.dart';
import 'package:numlab_frontend/core/theme/theme.dart';
import 'package:numlab_frontend/features/explanations/presentation/widgets/ai_explanation_view.dart';
import 'package:numlab_frontend/features/history/data/models/history_run_model.dart';
import 'package:numlab_frontend/features/history/domain/entities/entities.dart';
import 'package:numlab_frontend/features/history/presentation/bloc/bloc.dart';
import 'package:numlab_frontend/features/history/presentation/pages/history_detail_page.dart';
import 'package:numlab_frontend/features/history/presentation/pages/history_page.dart';
import 'package:numlab_frontend/features/history/presentation/widgets/history_input_values.dart';
import 'package:numlab_frontend/features/history/presentation/widgets/history_list.dart';
import 'package:numlab_frontend/features/history/presentation/widgets/history_list_item.dart';
import 'package:numlab_frontend/features/history/presentation/widgets/history_run_metadata.dart';
import 'package:numlab_frontend/features/solvers/domain/models/models.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/charts/solver_chart_view.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/result/solver_result_summary.dart';
import 'package:numlab_frontend/shared/widgets/widgets.dart';

class HistoryUiSource extends Fake implements HistoryBloc {
  HistoryUiSource(this.current);
  HistoryState current;
  final events = <HistoryEvent>[];
  final controller = StreamController<HistoryState>.broadcast();
  @override
  HistoryState get state => current;
  @override
  Stream<HistoryState> get stream => controller.stream;
  @override
  void add(HistoryEvent event) => events.add(event);
  void change(HistoryState state) {
    current = state;
    controller.add(state);
  }

  @override
  Future<void> close() => controller.close();
}

HistoryRun historyFixture({
  String method = 'integration/simpson-13',
  String? status = 'converged',
  dynamic graph,
}) => HistoryRun(
  id: '550e8400-e29b-41d4-a716-446655440000',
  userId: 'student',
  method: method,
  createdAt: DateTime.utc(2026, 10, 12, 16, 32),
  inputPayload: const {
    'equation': 'exp(-x^2)',
    'lowerBound': 0,
    'upperBound': 1,
    'subintervals': 10,
  },
  outputPayload: {
    'status': ?status,
    'finalAnswer': const {'integral': .7468241328},
    'warnings': const ['Approximate numerical result'],
    'graphData': ?graph,
  },
);

const historyPagination = Pagination(
  total: 1,
  limit: 20,
  offset: 0,
  hasMore: false,
);

Widget historyHarness(
  Widget child, {
  bool dark = false,
  double scale = 1,
  double keyboard = 0,
}) => MaterialApp(
  theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
  home: MediaQuery(
    data: MediaQueryData(
      textScaler: TextScaler.linear(scale),
      viewInsets: EdgeInsets.only(bottom: keyboard),
      disableAnimations: true,
    ),
    child: child,
  ),
);

void main() {
  for (final dark in [false, true]) {
    for (final category in SolverCategory.values) {
      testWidgets(
        '${category.id} saved cards in ${dark ? 'dark' : 'light'} theme',
        (tester) async {
          final method = SolverMethodRegistry.getByCategory(category).first;
          final run = HistoryRunModel.fromJson({
            'id': 'summary-run',
            'method': method.id,
            'createdAt': '2026-10-12T16:32:00Z',
            'summaryPayload': {
              'method': method.name,
              'status': 'converged',
              'equation': 'exp(-x^2)',
            },
          }).toEntity();
          await tester.pumpWidget(
            historyHarness(
              Scaffold(body: HistoryListItem(run: run)),
              dark: dark,
            ),
          );
          expect(find.text(method.name), findsOneWidget);
          expect(find.text('exp(-x^2)'), findsNothing);
          expect(
            find.text(switch (category) {
              SolverCategory.ode => 'Solve ODE',
              SolverCategory.linearAlgebra => 'Solve Ax = b',
              _ => category.displayName,
            }),
            findsOneWidget,
          );
          expect(find.text('CONVERGED'), findsNothing);
          expect(
            find.text(HistoryRunMetadata.date(run.createdAt)),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
        },
      );
    }
    for (final entry in [
      ('converged', AppStatus.success),
      ('not_converged', AppStatus.warning),
      ('diverged', AppStatus.error),
      ('max_iterations_reached', AppStatus.warning),
      ('custom_status', AppStatus.info),
      (null, AppStatus.info),
    ]) {
      testWidgets('truthful status ${entry.$1} in ${dark ? 'dark' : 'light'}', (
        tester,
      ) async {
        final run = historyFixture(status: entry.$1);
        await tester.pumpWidget(
          historyHarness(
            Scaffold(body: HistoryListItem(run: run)),
            dark: dark,
          ),
        );
        if (entry.$1 == 'converged') {
          expect(find.byType(AppBadge), findsNothing);
          return;
        }
        final badge = tester.widget<AppBadge>(find.byType(AppBadge));
        expect(badge.status, entry.$2);
        expect(
          badge.label,
          entry.$1?.replaceAll('_', ' ').toUpperCase() ??
              'Numerical status not supplied',
        );
        if (entry.$1 == null) expect(find.text('COMPLETED'), findsNothing);
      });
    }
    testWidgets(
      'history loading empty error and populated states ${dark ? 'dark' : 'light'}',
      (tester) async {
        final source = HistoryUiSource(const HistoryLoading());
        addTearDown(source.close);
        await tester.pumpWidget(
          historyHarness(HistoryPage(bloc: source), dark: dark),
        );
        expect(
          find.byKey(const Key('history_loading_indicator')),
          findsOneWidget,
        );
        source.change(
          const HistoryLoaded(runs: [], pagination: historyPagination),
        );
        await tester.pumpAndSettle();
        expect(find.text('No calculations yet'), findsOneWidget);
        source.change(
          const HistoryError(failure: NetworkFailure(message: 'Offline')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Offline'), findsOneWidget);
        await tester.tap(find.byKey(const Key('history_retry_button')));
        await tester.pumpAndSettle();
        expect(source.events, [const HistoryLoadRequested()]);
        source.change(
          HistoryLoaded(
            runs: [historyFixture()],
            pagination: historyPagination,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(HistoryListItem), findsOneWidget);
        expect(
          find.text('All your saved calculations are displayed.'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'saved detail preserves structured input and result without requests ${dark ? 'dark' : 'light'}',
      (tester) async {
        final run = HistoryRun(
          id: 'persisted',
          method: 'linear/gauss-elimination',
          createdAt: DateTime(2026),
          inputPayload: const {
            'matrix': [
              [1, 2],
              [3, 4],
            ],
            'constants': [5, 6],
          },
          outputPayload: const {
            'status': 'not_converged',
            'finalAnswer': {
              'solution': [7, 8],
              'extra': {'retained': true},
            },
            'warnings': ['Saved warning'],
            'explanation': {
              'summary': 'Deterministic saved text',
              'steps': ['Stored step'],
            },
          },
          aiExplanations: [
            HistoryExplanation(
              id: 'one',
              responseText: 'First saved explanation',
              createdAt: DateTime(2026),
            ),
            HistoryExplanation(
              id: 'two',
              responseText: 'Second saved explanation',
              focusMode: 'warnings',
              createdAt: DateTime(2026),
            ),
          ],
        );
        final source = HistoryUiSource(HistoryDetailLoaded(run: run));
        addTearDown(source.close);
        await tester.pumpWidget(
          historyHarness(
            HistoryDetailPage(runId: run.id, bloc: source),
            dark: dark,
          ),
        );
        await tester.pumpAndSettle();
        final summary = tester.widget<SolverResultSummary>(
          find.byType(SolverResultSummary),
        );
        expect(summary.result.finalAnswer['solution'], [7, 8]);
        expect(summary.result.finalAnswer['extra'], {'retained': true});
        expect(summary.result.input, run.inputPayload);
        for (final text in [
          'Saved warning',
          'Deterministic saved text',
          'Stored step',
          'First saved explanation',
          'Second saved explanation',
        ]) {
          expect(find.text(text), findsOneWidget);
        }
        expect(find.text('No saved graph'), findsOneWidget);
        expect(find.text('Execution time: 0 ms'), findsNothing);
        expect(find.byType(AiExplanationView), findsNothing);
        expect(source.events, isEmpty);
        await tester.pumpWidget(
          historyHarness(
            HistoryDetailPage(runId: run.id, bloc: source),
            dark: !dark,
          ),
        );
        await tester.pumpAndSettle();
        expect(source.events, isEmpty);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'refresh retains runs and suppresses page requests until it finishes',
    (tester) async {
      final run = historyFixture();
      final source = HistoryUiSource(
        HistoryLoaded(runs: [run], pagination: historyPagination),
      );
      addTearDown(source.close);
      await tester.pumpWidget(historyHarness(HistoryPage(bloc: source)));
      final indicator = tester.widget<RefreshIndicator>(
        find.byType(RefreshIndicator),
      );
      var finished = false;
      final pending = indicator.onRefresh().then((_) => finished = true);
      source.change(
        HistoryRefreshing(runs: [run], pagination: historyPagination),
      );
      await tester.pumpAndSettle();
      expect(finished, isFalse);
      expect(find.byType(HistoryListItem), findsOneWidget);
      expect(
        tester.widget<HistoryList>(find.byType(HistoryList)).isRefreshing,
        isTrue,
      );
      source.change(HistoryLoaded(runs: [run], pagination: historyPagination));
      await tester.pumpAndSettle();
      await pending;
      expect(finished, isTrue);
      expect(source.events, [const HistoryRefreshRequested()]);
    },
  );

  for (final graph in <Map<String, dynamic>?>[
    null,
    <String, dynamic>{'type': 'curve', 'points': <dynamic>[]},
    <String, dynamic>{
      'type': 'curve',
      'points': [
        {'x': 0, 'y': 1},
        {'x': 1, 'y': 2},
      ],
    },
  ]) {
    testWidgets('persisted graph availability $graph', (
      tester,
    ) async {
      final run = historyFixture(graph: graph);
      final source = HistoryUiSource(HistoryDetailLoaded(run: run));
      addTearDown(source.close);
      await tester.pumpWidget(
        historyHarness(HistoryDetailPage(runId: run.id, bloc: source)),
      );
      await tester.pumpAndSettle();
      if (graph == null || (graph['points'] as List).isEmpty) {
        expect(find.byType(SolverChartView), findsNothing);
        expect(
          find.text(
            graph == null ? 'No saved graph' : 'No plottable coordinates',
          ),
          findsOneWidget,
        );
      } else {
        expect(find.byType(SolverChartView), findsOneWidget);
      }
      expect(source.events, isEmpty);
      expect(find.byType(SolverResultSummary), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('original inputs and output-recorded inputs remain distinct', (
    tester,
  ) async {
    final run = HistoryRun(
      id: 'stored',
      method: 'root/bisection',
      createdAt: DateTime(2026),
      inputPayload: const {
        'equation': 'x^2-4',
        'lowerBound': 0,
        'optional': null,
      },
      outputPayload: const {
        'input': {'equation': 'x^2 - 4', 'lowerBound': 0, 'normalized': true},
      },
    );
    final source = HistoryUiSource(HistoryDetailLoaded(run: run));
    addTearDown(source.close);
    await tester.pumpWidget(
      historyHarness(HistoryDetailPage(runId: run.id, bloc: source)),
    );
    await tester.pumpAndSettle();
    final inputs = tester
        .widgetList<HistoryInputValues>(find.byType(HistoryInputValues))
        .toList();
    expect(inputs[0].values, same(run.inputPayload));
    expect(inputs[1].values, run.outputPayload['input']);
    expect(find.text('x^2-4'), findsOneWidget);
    expect(find.text('x^2 - 4'), findsOneWidget);
    expect(find.text('Optional'), findsNothing);
    expect(find.text('null'), findsNothing);
    expect(find.text('Inputs recorded in result'), findsOneWidget);
    expect(source.events, isEmpty);
  });

  testWidgets(
    'history replaces borrowed scroll controllers without disposing them',
    (tester) async {
      final first = ScrollController();
      final second = ScrollController();
      addTearDown(first.dispose);
      addTearDown(second.dispose);
      Widget list(ScrollController controller) => historyHarness(
        Scaffold(
          body: HistoryList(
            runs: [historyFixture()],
            isLoadingMore: false,
            hasMore: false,
            scrollController: controller,
          ),
        ),
      );
      await tester.pumpWidget(list(first));
      expect(first.hasClients, isTrue);
      await tester.pumpWidget(list(second));
      await tester.pumpAndSettle();
      expect(first.hasClients, isFalse);
      expect(second.hasClients, isTrue);
      await tester.pumpWidget(const SizedBox.shrink());
      void listener() {}
      first
        ..addListener(listener)
        ..removeListener(listener);
      second
        ..addListener(listener)
        ..removeListener(listener);
      expect(second.hasClients, isFalse);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('history disposes its internally owned scroll controller', (
    tester,
  ) async {
    await tester.pumpWidget(
      historyHarness(
        Scaffold(
          body: HistoryList(
            runs: [historyFixture()],
            isLoadingMore: false,
            hasMore: false,
          ),
        ),
      ),
    );
    final controller = tester
        .widget<ListView>(find.byType(ListView))
        .controller!;
    await tester.pumpWidget(const SizedBox.shrink());
    expect(() => controller.addListener(() {}), throwsFlutterError);
  });

  for (final size in [const Size(320, 568), const Size(1280, 900)]) {
    for (final scale in [1.0, 3.0]) {
      testWidgets('history/detail at $size and ${scale}x text with keyboard', (
        tester,
      ) async {
        await tester.binding.setSurfaceSize(size);
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final run = historyFixture(
          method: 'differentiation/function-finite-difference',
        );
        final source = HistoryUiSource(
          HistoryLoaded(runs: [run], pagination: historyPagination),
        );
        addTearDown(source.close);
        await tester.pumpWidget(
          historyHarness(
            HistoryPage(bloc: source),
            scale: scale,
            keyboard: 180,
          ),
        );
        expect(tester.takeException(), isNull);
        source.change(HistoryDetailLoaded(run: run));
        await tester.pumpAndSettle();
        await tester.pumpWidget(
          historyHarness(
            HistoryDetailPage(runId: run.id, bloc: source),
            scale: scale,
            keyboard: 180,
          ),
        );
        await tester.pumpAndSettle();
        await tester.drag(
          find.byType(SingleChildScrollView).first,
          const Offset(0, -500),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets(
    'history cards satisfy Android touch target and label guidelines',
    (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        historyHarness(
          Scaffold(
            body: HistoryListItem(run: historyFixture(), onTap: () {}),
          ),
        ),
      );
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      semantics.dispose();
    },
  );
}
