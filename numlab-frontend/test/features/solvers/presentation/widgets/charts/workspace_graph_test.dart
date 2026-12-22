import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:numlab_frontend/core/theme/theme.dart';
import 'package:numlab_frontend/features/solvers/domain/entities/solver_graph_data.dart';
import 'package:numlab_frontend/features/solvers/domain/entities/solver_result.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/charts/solver_graph_panel.dart';

void main() {
  Future<void> mount(
    WidgetTester tester, {
    dynamic raw,
    SolverGraphData? typed,
    bool dark = false,
    double scale = 1,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
        home: MediaQuery(
          data: MediaQueryData(
            textScaler: TextScaler.linear(scale),
            disableAnimations: true,
          ),
          child: Scaffold(
            body: SingleChildScrollView(
              child: SolverGraphPanel(
                result: SolverResult(
                  method: 'Method',
                  finalAnswer: const {'value': 2},
                  graphData: raw,
                  typedGraphData: typed,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  final unavailable = <String, dynamic>{
    'missing': null,
    'empty list': <dynamic>[],
    'empty map': <String, dynamic>{},
    'invalid': [
      {'x': 'bad', 'y': 2},
    ],
    'incomplete': [
      {'x': 1},
    ],
    'unknown structure': {
      'other': [1, 2],
    },
  };
  for (final entry in unavailable.entries) {
    testWidgets('${entry.key} graph is explicit and does not invent a plot', (
      tester,
    ) async {
      await mount(tester, raw: entry.value);
      expect(find.byKey(const Key('workspace_graph_empty')), findsOneWidget);
      expect(find.byType(LineChart), findsNothing);
      expect(find.textContaining('numerical result'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  const points = [CoordinatePoint(x: 0, y: 1), CoordinatePoint(x: 1, y: 2)];
  const graphs = <SolverGraphData>[
    CurveGraphData(points: points, label: 'Trajectory y(x)'),
    InterpolationGraphData(
      originalPoints: points,
      sampledCurve: points,
      predictedPoint: CoordinatePoint(x: .5, y: 1.5),
    ),
    DifferentiationGraphData(
      originalPoints: points,
      stencilPoints: points,
      derivativePoint: CoordinatePoint(x: .5, y: 1.5),
    ),
  ];
  for (final dark in [false, true]) {
    for (final graph in graphs) {
      testWidgets(
        '${graph.runtimeType} theme, series, touch and reduced motion ${dark ? 'dark' : 'light'}',
        (tester) async {
          await mount(tester, typed: graph, dark: dark);
          final chart = tester.widget<LineChart>(find.byType(LineChart));
          expect(chart.duration, Duration.zero);
          expect(chart.data.lineTouchData.enabled, isTrue);
          expect(chart.data.minX, lessThan(graph.minX));
          expect(chart.data.maxX, greaterThan(graph.maxX));
          expect(
            chart.data.lineBarsData.first.color,
            (dark ? AppTheme.darkTheme : AppTheme.lightTheme)
                .colorScheme
                .primary
                .withValues(alpha: graph is DifferentiationGraphData ? 0.4 : 1),
          );
          expect(
            chart.data.lineBarsData.length,
            graph is CurveGraphData ? 1 : 3,
          );
          expect(
            find.text(
              'Axes: x (horizontal), ${graph is InterpolationGraphData ? 'y' : 'f(x)'} (vertical). Plot labels use rounded values.',
            ),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
        },
      );
    }
    testWidgets(
      'small screen and enlarged labels scroll ${dark ? 'dark' : 'light'}',
      (tester) async {
        tester.view.physicalSize = const Size(320, 568);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await mount(tester, typed: graphs.first, dark: dark, scale: 3);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'invalid typed coordinates do not masquerade as graph availability',
    (tester) async {
      await mount(
        tester,
        typed: const CurveGraphData(
          points: [CoordinatePoint(x: double.nan, y: 1)],
        ),
      );
      expect(find.text('No plottable coordinates'), findsOneWidget);
      expect(find.byType(LineChart), findsNothing);
    },
  );

  testWidgets(
    'mixed valid and invalid raw points retain the valid coordinates',
    (tester) async {
      await mount(
        tester,
        raw: [
          {'x': 0, 'y': 1},
          {'x': 'bad', 'y': 1},
          {'x': 1, 'y': 2},
        ],
      );
      final chart = tester.widget<LineChart>(find.byType(LineChart));
      expect(chart.data.lineBarsData.single.spots, [
        const FlSpot(0, 1),
        FlSpot.nullSpot,
        const FlSpot(1, 2),
      ]);
    },
  );
}
