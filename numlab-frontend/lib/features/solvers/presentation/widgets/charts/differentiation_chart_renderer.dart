import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:numlab_frontend/core/theme/app_colors.dart';
import 'package:numlab_frontend/core/theme/app_motion.dart';
import 'package:numlab_frontend/features/solvers/domain/entities/solver_graph_data.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/charts/chart_downsampler.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/charts/chart_plot_bounds.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/charts/chart_theme_adapter.dart';

/// Renders tabular numerical differentiation data displaying:
/// 1. Original input tabular dataset points (scatter dots)
/// 2. Stencil evaluation points (highlighted stencil nodes)
/// 3. Evaluated derivative coordinate point (distinct target dot)
class DifferentiationChartRenderer extends StatefulWidget {
  const DifferentiationChartRenderer({
    required this.data,
    this.height = 220,
    this.workspaceStyle = false,
    super.key,
  });

  /// The domain differentiation graph data model.
  final DifferentiationGraphData data;

  /// Height constraint for the chart canvas.
  final double height;
  final bool workspaceStyle;

  @override
  State<DifferentiationChartRenderer> createState() =>
      _DifferentiationChartRendererState();
}

class _DifferentiationChartRendererState
    extends State<DifferentiationChartRenderer> {
  late List<FlSpot> originalSpots;
  late List<FlSpot> stencilSpots;
  late FlSpot? derivativeSpot;
  late ChartPlotBounds bounds;

  void _prepare() {
    originalSpots = ChartDownsampler.toOptimizedSpots(
      widget.data.originalPoints,
    );

    stencilSpots = widget.data.stencilPoints
        .where((p) => p.isValid)
        .map((p) => FlSpot(p.x, p.y))
        .toList(growable: false);

    final derivativePoint = widget.data.derivativePoint;
    derivativeSpot = (derivativePoint != null && derivativePoint.isValid)
        ? FlSpot(derivativePoint.x, derivativePoint.y)
        : null;

    bounds = ChartPlotBounds(widget.data, xPadding: .06);
  }

  @override
  void initState() {
    super.initState();
    _prepare();
  }

  @override
  void didUpdateWidget(DifferentiationChartRenderer oldWidget) {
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
            'No differentiation plot widget.data available',
            key: Key('differentiation_chart_empty_text'),
          ),
        ),
      );
    }

    final lineBars = <LineChartBarData>[];
    final seriesNames = <String>[];

    // Original points line / scatter
    if (originalSpots.isNotEmpty) {
      seriesNames.add('Data Point');
      lineBars.add(
        LineChartBarData(
          spots: originalSpots,
          curveSmoothness: 0.2,
          color:
              (widget.workspaceStyle
                      ? Theme.of(context).colorScheme.primary
                      : AppColors.primary)
                  .withValues(alpha: 0.4),
          barWidth: 1.5,
          dotData: FlDotData(
            getDotPainter: (spot, percent, barData, index) =>
                FlDotCirclePainter(
                  radius: 3.5,
                  color: (widget.workspaceStyle
                      ? Theme.of(context).colorScheme.primary
                      : AppColors.primary),
                  strokeWidth: 1,
                  strokeColor: widget.workspaceStyle
                      ? Theme.of(context).colorScheme.surface
                      : Colors.white,
                ),
          ),
        ),
      );
    }

    // Stencil points highlight
    if (stencilSpots.isNotEmpty) {
      seriesNames.add('Stencil Node');
      lineBars.add(
        LineChartBarData(
          spots: stencilSpots,
          barWidth: 0,
          dotData: FlDotData(
            getDotPainter: (spot, percent, barData, index) =>
                FlDotCirclePainter(
                  radius: 5.5,
                  color: (widget.workspaceStyle
                      ? Theme.of(context).colorScheme.tertiary
                      : AppColors.accent),
                  strokeWidth: 2,
                  strokeColor: widget.workspaceStyle
                      ? Theme.of(context).colorScheme.surface
                      : Colors.white,
                ),
          ),
        ),
      );
    }

    // Derivative point marker
    if (derivativeSpot case final target?) {
      seriesNames.add('Evaluation point');
      lineBars.add(
        LineChartBarData(
          spots: [target],
          barWidth: 0,
          dotData: FlDotData(
            getDotPainter: (spot, percent, barData, index) =>
                FlDotCirclePainter(
                  radius: 6.5,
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
            key: Key('differentiation_chart_invalid_text'),
          ),
        ),
      );
    }

    return RepaintBoundary(
      key: const Key('differentiation_chart_repaint_boundary'),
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
