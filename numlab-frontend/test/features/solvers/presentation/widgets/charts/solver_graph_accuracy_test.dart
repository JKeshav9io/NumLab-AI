import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:numlab_frontend/core/theme/theme.dart';
import 'package:numlab_frontend/features/solvers/data/models/solver_graph_data_model.dart';
import 'package:numlab_frontend/features/solvers/domain/entities/solver_graph_data.dart';
import 'package:numlab_frontend/features/solvers/domain/entities/solver_result.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/charts/solver_graph_panel.dart';

void main() {
  Future<void> mount(WidgetTester tester, SolverResult result) =>
      tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: SingleChildScrollView(
              child: SolverGraphPanel(result: result),
            ),
          ),
        ),
      );
  testWidgets(
    'Newton tangent endpoints and iteration evaluations use actual solver values',
    (tester) async {
      const result = SolverResult(
        method: 'Newton-Raphson Method',
        input: {'equation': 'x^2-2'},
        finalAnswer: {'root': 1.5},
        graphData: [
          {'x': 1, 'y': -1},
          {'x': 2, 'y': 2},
        ],
        iterations: [
          {
            'iteration': 1,
            'x': 1,
            'fX': -1,
            'xNext': 1.5,
            'tangentPoints': [
              {'x': 1, 'y': -1},
              {'x': 1.5, 'y': 0},
            ],
          },
        ],
      );
      await mount(tester, result);
      final chart = tester.widget<LineChart>(find.byType(LineChart));
      expect(chart.data.lineBarsData, hasLength(3));
      expect(chart.data.lineBarsData[1].spots, const [
        FlSpot(1, -1),
        FlSpot(1.5, 0),
      ]);
      expect(chart.data.lineBarsData[2].spots, const [FlSpot(1, -1)]);
      expect(chart.data.lineBarsData.every((line) => !line.isCurved), isTrue);
      expect(find.textContaining('Newton tangents'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'unrepresentable graph ranges keep the result available without a rendering failure',
    (tester) async {
      await mount(
        tester,
        const SolverResult(
          method: 'Bisection',
          finalAnswer: {'root': 0},
          graphData: [
            {'x': -1.6e308, 'y': -1},
            {'x': 1.6e308, 'y': 1},
          ],
        ),
      );
      expect(find.text('Values exceed the graph range'), findsOneWidget);
      expect(find.byType(LineChart), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'invalid samples create line gaps instead of connecting across the domain',
    (tester) async {
      final data =
          SolverGraphDataModel.fromDynamic([
                {'x': -1, 'y': -1},
                {'x': 0, 'y': null},
                {'x': 1, 'y': 1},
              ])!
              as CurveGraphData;
      expect(data.segments, hasLength(2));
      await mount(
        tester,
        SolverResult(
          method: 'Bisection Method',
          finalAnswer: const {'root': 1},
          typedGraphData: data,
        ),
      );
      final chart = tester.widget<LineChart>(find.byType(LineChart));
      expect(
        chart.data.lineBarsData.first.spots.where((point) => point.isNull()),
        hasLength(1),
      );
      expect(tester.takeException(), isNull);
    },
  );

  test(
    'a derivative is retained as a slope and never invented as a function value',
    () {
      final data =
          SolverGraphDataModel.fromDynamic({
                'originalPoints': [
                  {'x': 1, 'y': 1},
                ],
                'stencilPoints': [
                  {'x': 1, 'y': 1},
                ],
                'derivativePoint': {'x': 1, 'derivative': 2},
              })!
              as DifferentiationGraphData;
      expect(data.derivativePoint, isNull);
      expect(data.derivativeValue, 2);
    },
  );
}
