import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:numlab_frontend/core/theme/app_colors.dart';
import 'package:numlab_frontend/core/theme/app_motion.dart';
import 'package:numlab_frontend/features/solvers/domain/entities/solver_graph_data.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/charts/chart_downsampler.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/charts/chart_plot_bounds.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/charts/chart_theme_adapter.dart';

/// Renders a continuous or discrete 2D curve from [CurveGraphData] using fl_chart.
///
/// Designed for:
/// - Root-Finding f(x) functions
/// - ODE trajectories (x_n, y_n)
/// - Numerical Integration integrands with area shading
/// - Function Finite Differentiation sampled curves
class CurveChartRenderer extends StatefulWidget {
  const CurveChartRenderer({
    required this.data,
    this.lineColor,
    this.showAreaFill = false,
    this.height = 220,
    this.workspaceStyle = false,
    this.tangentLines = const [],
    this.iterationPoints = const [],
    this.xAxisLabel = 'x',
    this.yAxisLabel = 'y',
    super.key,
  });

  /// The domain curve data containing verified [CoordinatePoint] values.
  final CurveGraphData data;

  /// Optional custom line color (defaults to [AppColors.primary]).
  final Color? lineColor;

  /// Whether to render semi-transparent area shading below the curve.
  final bool showAreaFill;

  /// Height constraint for the chart canvas.
  final double height;
  final bool workspaceStyle;
  final List<List<CoordinatePoint>> tangentLines;
  final List<CoordinatePoint> iterationPoints;
  final String xAxisLabel;
  final String yAxisLabel;

  @override
  State<CurveChartRenderer> createState() => _CurveChartRendererState();
}

class _CurveChartRendererState extends State<CurveChartRenderer> {
  late List<FlSpot> spots;
  late ChartPlotBounds bounds;

  void _prepare() {
    final segments = widget.data.segments;
    spots = segments.isEmpty
        ? ChartDownsampler.toOptimizedSpots(widget.data.points)
        : [
            for (var index = 0; index < segments.length; index++) ...[
              if (index > 0) FlSpot.nullSpot,
              ...ChartDownsampler.toOptimizedSpots(segments[index]),
            ],
          ];
    bounds = ChartPlotBounds(
      CurveGraphData(
        points: [
          ...widget.data.points,
          ...widget.tangentLines.expand((line) => line),
          ...widget.iterationPoints,
          if (widget.showAreaFill && widget.data.points.isNotEmpty)
            CoordinatePoint(x: widget.data.points.first.x, y: 0),
        ],
      ),
      xPadding: .05,
    );
  }

  @override
  void initState() {
    super.initState();
    _prepare();
  }

  @override
  void didUpdateWidget(CurveChartRenderer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.data, widget.data) ||
        oldWidget.tangentLines != widget.tangentLines ||
        oldWidget.iterationPoints != widget.iterationPoints ||
        oldWidget.showAreaFill != widget.showAreaFill) {
      _prepare();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.data.points.isEmpty) {
      return SizedBox(
        height: widget.height,
        child: const Center(
          child: Text(
            'No curve points available for plotting',
            key: Key('curve_chart_empty_text'),
          ),
        ),
      );
    }

    if (spots.isEmpty) {
      return SizedBox(
        height: widget.height,
        child: const Center(
          child: Text(
            'No valid coordinate points to plot',
            key: Key('curve_chart_invalid_text'),
          ),
        ),
      );
    }

    final color =
        widget.lineColor ??
        (widget.workspaceStyle
            ? Theme.of(context).colorScheme.primary
            : AppColors.primary);

    final lineBarData = LineChartBarData(
      spots: spots,
      curveSmoothness: 0.25,
      color: color,
      barWidth: 2.5,
      isStrokeCapRound: true,
      dotData: FlDotData(
        show: spots.length <= 25,
        getDotPainter: (spot, percent, barData, index) => FlDotCirclePainter(
          radius: 3,
          color: color,
          strokeWidth: 1.5,
          strokeColor: widget.workspaceStyle
              ? Theme.of(context).colorScheme.surface
              : Colors.white,
        ),
      ),
      belowBarData: BarAreaData(
        show: widget.showAreaFill,
        color: color.withValues(alpha: 0.15),
        applyCutOffY: true,
      ),
      aboveBarData: BarAreaData(
        show: widget.showAreaFill,
        color: color.withValues(alpha: .15),
        applyCutOffY: true,
      ),
    );

    return RepaintBoundary(
      key: const Key('curve_chart_repaint_boundary'),
      child: SizedBox(
        height: widget.height,
        child: LineChart(
          LineChartData(
            lineTouchData: ChartThemeAdapter.buildTouchData(
              context,
              seriesNameResolver: (barIndex, spot) => barIndex == 0
                  ? widget.data.label ?? widget.yAxisLabel
                  : barIndex <= widget.tangentLines.length
                  ? widget.tangentLines[barIndex - 1].first.label ?? 'Tangent'
                  : widget.iterationPoints
                            .where(
                              (point) => point.x == spot.x && point.y == spot.y,
                            )
                            .firstOrNull
                            ?.label ??
                        'Iteration',
            ),
            gridData: ChartThemeAdapter.buildGridData(context),
            titlesData: ChartThemeAdapter.buildTitlesData(
              context,
              workspaceStyle: widget.workspaceStyle,
              minX: bounds.minX,
              maxX: bounds.maxX,
              minY: bounds.minY,
              maxY: bounds.maxY,
              xAxisLabel: widget.xAxisLabel,
              yAxisLabel: widget.yAxisLabel,
            ),
            borderData: ChartThemeAdapter.buildBorderData(context),
            minX: bounds.minX,
            maxX: bounds.maxX,
            minY: bounds.minY,
            maxY: bounds.maxY,
            lineBarsData: [
              lineBarData,
              for (final line in widget.tangentLines)
                LineChartBarData(
                  spots: [for (final point in line) FlSpot(point.x, point.y)],
                  barWidth: 1.5,
                  color: Theme.of(
                    context,
                  ).colorScheme.tertiary.withValues(alpha: .6),
                  dashArray: [5, 4],
                  dotData: const FlDotData(show: false),
                ),
              if (widget.iterationPoints.isNotEmpty)
                LineChartBarData(
                  spots: [
                    for (final point in widget.iterationPoints)
                      FlSpot(point.x, point.y),
                  ],
                  barWidth: 0,
                  color: Theme.of(context).colorScheme.error,
                ),
            ],
          ),
          duration: AppMotion.duration(context, AppMotion.selection),
        ),
      ),
    );
  }
}
