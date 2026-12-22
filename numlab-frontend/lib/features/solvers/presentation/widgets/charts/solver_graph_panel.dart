import 'package:flutter/material.dart';
import 'package:numlab_frontend/core/theme/theme.dart';
import 'package:numlab_frontend/features/solvers/data/models/solver_graph_data_model.dart';
import 'package:numlab_frontend/features/solvers/domain/entities/solver_graph_data.dart';
import 'package:numlab_frontend/features/solvers/domain/entities/solver_result.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/charts/solver_chart_view.dart';
import 'package:numlab_frontend/shared/widgets/widgets.dart';

/// Parse once per immutable result, on first visit. A graph never starts a solve.
class SolverGraphPanel extends StatefulWidget {
  const SolverGraphPanel({
    required this.result,
    this.unavailableMessage,
    super.key,
  });
  final SolverResult result;
  final String? unavailableMessage;
  @override
  State<SolverGraphPanel> createState() => _SolverGraphPanelState();
}

class _SolverGraphPanelState extends State<SolverGraphPanel> {
  late SolverGraphData? _data;
  late bool _hasValidPoints;
  List<List<CoordinatePoint>> _tangents = const [];
  List<CoordinatePoint> _iterationPoints = const [];
  String _xLabel = 'x';
  String _yLabel = 'f(x)';
  String _title = 'Function plot';
  void _resolve() {
    _tangents = [];
    _iterationPoints = [];
    _xLabel = 'x';
    _yLabel = 'f(x)';
    _title = 'Function plot';
    _data =
        widget.result.typedGraphData ??
        SolverGraphDataModel.fromDynamic(widget.result.graphData);
    final result = widget.result;
    if (result.input.containsKey('y0')) {
      _title = 'Solution trajectory';
      _yLabel = 'y(x)';
    } else if (result.input.containsKey('subintervals') ||
        result.method.toLowerCase().contains('gauss-legendre')) {
      _title = 'Integrand & area';
    } else if (_data is InterpolationGraphData) {
      _title = 'Interpolation curve';
      _yLabel = 'y';
    } else if (_data is DifferentiationGraphData) {
      _title = 'Differentiation stencil';
      _yLabel = 'f(x)';
    }
    if (result.input.containsKey('matrix') && _data == null) {
      final residuals = <CoordinatePoint>[];
      final hasResiduals = result.iterations.any(
        (row) => row is Map && row['residualNorm'] is num,
      );
      final label = hasResiduals ? 'Residual norm' : 'Step change';
      for (final row in result.iterations) {
        if (row is! Map) continue;
        final point = CoordinatePoint.tryParse({
          'x': row['iteration'],
          'y': hasResiduals ? row['residualNorm'] : row['error'],
        });
        if (point != null) residuals.add(point);
      }
      if (residuals.isNotEmpty) {
        _data = CurveGraphData(points: residuals, label: label);
        _xLabel = 'Iteration';
        _yLabel = label;
        _title = 'Convergence';
      }
    } else if (_data is CurveGraphData && !result.input.containsKey('y0')) {
      for (final row in result.iterations) {
        if (row is! Map) continue;
        final tangent = row['tangentPoints'];
        if (tangent is List) {
          final line = [
            for (final point in tangent)
              ?CoordinatePoint.tryParse(
                point,
                defaultLabel: 'Iteration ${row['iteration']} tangent',
              ),
          ];
          if (line.length == 2) _tangents.add(line);
        }
        final point = CoordinatePoint.tryParse({
          'x': row['c'] ?? row['x'] ?? row['x1'],
          'y': row['fC'] ?? row['fX'] ?? row['fX1'],
        }, defaultLabel: 'Iteration ${row['iteration']}');
        if (point != null) _iterationPoints.add(point);
      }
      _tangents = _tangents
          .skip((_tangents.length - 12).clamp(0, _tangents.length))
          .toList();
    }
    _hasValidPoints = switch (_data) {
      CurveGraphData(:final points) => points.any((point) => point.isValid),
      InterpolationGraphData(:final allPoints) => allPoints.any(
        (point) => point.isValid,
      ),
      DifferentiationGraphData(:final allPoints) => allPoints.any(
        (point) => point.isValid,
      ),
      null => false,
    };
  }

  @override
  void initState() {
    super.initState();
    _resolve();
  }

  @override
  void didUpdateWidget(SolverGraphPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.result, widget.result)) _resolve();
  }

  @override
  Widget build(BuildContext context) {
    if (!_hasValidPoints) {
      return AppCard(
        child: AppStatePanel(
          key: const Key('workspace_graph_empty'),
          title: widget.result.hasGraphData
              ? 'No plottable coordinates'
              : 'No graph data',
          message:
              widget.unavailableMessage ??
              (widget.result.hasGraphData
                  ? 'The returned graph data contains no valid coordinate points. The numerical result is still available in Results.'
                  : 'This calculation did not return graph data. The numerical result is available in Results.'),
          status: widget.result.hasGraphData ? AppStatus.warning : null,
          icon: Icons.show_chart,
        ),
      );
    }
    return SolverChartView(
      graphData: _data,
      title: _title,
      subtitle: widget.result.method,
      workspaceStyle: true,
      showAreaFill: _title == 'Integrand & area',
      tangentLines: _tangents,
      iterationPoints: _iterationPoints,
      xAxisLabel: _xLabel,
      yAxisLabel: _yLabel,
    );
  }
}
