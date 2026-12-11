import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:numlab_frontend/core/theme/app_colors.dart';
import 'package:numlab_frontend/core/theme/app_motion.dart';
import 'package:numlab_frontend/features/solvers/domain/entities/solver_graph_data.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/charts/chart_downsampler.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/charts/chart_plot_bounds.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/charts/chart_theme_adapter.dart';

/// Renders multi-series interpolation graphs combining:
/// 1. Continuous fitted polynomial / spline curve (smooth line)
/// 2. Original input dataset nodes (prominent scatter dots)
/// 3. Evaluated target predicted point (accent highlight marker)
class InterpolationChartRenderer extends StatefulWidget {
  const InterpolationChartRenderer({
    required this.data,
    this.height = 220,
    this.workspaceStyle = false,
    super.key,
  });

  /// The domain interpolation graph data model.
  final InterpolationGraphData data;

  /// Height constraint for the chart canvas.
  final double height;
  final bool workspaceStyle;

  @override
  State<InterpolationChartRenderer> createState() =>
      _InterpolationChartRendererState();
}

class _InterpolationChartRendererState
    extends State<InterpolationChartRenderer> {
  late List<FlSpot> curveSpots;
  late List<FlSpot> originalSpots;
  late FlSpot? predictedSpot;
  late ChartPlotBounds bounds;

  void _prepare() {
    // 1. Fitted curve series
    curveSpots = ChartDownsampler.toOptimizedSpots(widget.data.sampledCurve);

    // 2. Original dataset points series
    originalSpots = widget.data.originalPoints
        .where((p) => p.isValid)
        .map((p) => FlSpot(p.x, p.y))
        .toList(growable: false);

    // 3. Predicted target point series
    final predictedPoint = widget.data.predictedPoint;
    predictedSpot = (predictedPoint != null && predictedPoint.isValid)
        ? FlSpot(predictedPoint.x, predictedPoint.y)
        : null;

    bounds = ChartPlotBounds(widget.data, xPadding: .06);
  }

  @override
  void initState() {
    super.initState();
    _prepare();
  }

  @override
  void didUpdateWidget(InterpolationChartRenderer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.data, widget.data)) _prepare();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.data.isEmpty) {
      return SizedBox(
        height: widget.height,
        child: const Center(
          child: Text(
            'No interpolation plot widget.data available',
            key: Key('interpolation_chart_empty_text'),
          ),
        ),
      );
    }

    final lineBars = <LineChartBarData>[];
    final seriesNames = <String>[];

    // Add continuous curve line
    if (curveSpots.isNotEmpty) {
      seriesNames.add('Fitted Curve');
      lineBars.add(
        LineChartBarData(
          spots: curveSpots,
          curveSmoothness: 0.2,
          color: (widget.workspaceStyle
              ? Theme.of(context).colorScheme.primary
              : AppColors.primary),
          barWidth: 2.2,
          dotData: const FlDotData(show: false),
        ),
      );
    }

    // Add original scatter points
    if (originalSpots.isNotEmpty) {
      seriesNames.add('Data Node');
      lineBars.add(
        LineChartBarData(
          spots: originalSpots,
          barWidth: 0,
          dotData: FlDotData(
            getDotPainter: (spot, percent, barData, index) =>
                FlDotCirclePainter(
                  radius: 4.5,
                  color: (widget.workspaceStyle
                      ? Theme.of(context).colorScheme.tertiary
                      : AppColors.accent),
                  strokeWidth: 1.5,
                  strokeColor: widget.workspaceStyle
                      ? Theme.of(context).colorScheme.surface
                      : Colors.white,
                ),
          ),
        ),
      );
    }

    // Add predicted point marker
    if (predictedSpot case final target?) {
      seriesNames.add('Target Point');
      lineBars.add(
        LineChartBarData(
          spots: [target],
          barWidth: 0,
          dotData: FlDotData(
            getDotPainter: (spot, percent, barData, index) =>
                FlDotCirclePainter(
                  radius: 6,
                  color: (widget.workspaceStyle
                      ? Theme.of(context).colorScheme.error
                      : AppColors.error),
                  strokeWidth: 2,
                  strokeColor: widget.workspaceStyle
                      ? Theme.of(context).colorScheme.surface
                      : Colors.white,
                ),
          ),
        ),
      );
    }

    if (lineBars.isEmpty) {
      return SizedBox(
        height: widget.height,
        child: const Center(
          child: Text(
            'No valid coordinate points to plot',
            key: Key('interpolation_chart_invalid_text'),
          ),
        ),
      );
    }

    return RepaintBoundary(
      key: const Key('interpolation_chart_repaint_boundary'),
      child: SizedBox(
        height: widget.height,
        child: LineChart(
          LineChartData(
            lineTouchData: ChartThemeAdapter.buildTouchData(
              context,
              seriesNameResolver: (barIndex, spot) =>
                  (barIndex >= 0 && barIndex < seriesNames.length)
                  ? seriesNames[barIndex]
                  : 'Point',
            ),
            gridData: ChartThemeAdapter.buildGridData(context),
            titlesData: ChartThemeAdapter.buildTitlesData(
              context,
              workspaceStyle: widget.workspaceStyle,
              minX: bounds.minX,
              maxX: bounds.maxX,
              minY: bounds.minY,
              maxY: bounds.maxY,
            ),
            borderData: ChartThemeAdapter.buildBorderData(context),
            minX: bounds.minX,
            maxX: bounds.maxX,
            minY: bounds.minY,
            maxY: bounds.maxY,
            lineBarsData: lineBars,
          ),
          duration: AppMotion.duration(context, AppMotion.selection),
        ),
      ),
    );
  }
}
