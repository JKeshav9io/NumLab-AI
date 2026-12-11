import 'package:numlab_frontend/features/solvers/domain/entities/solver_graph_data.dart';

/// Cached plot padding, retaining the existing renderer-specific ranges.
class ChartPlotBounds {
  ChartPlotBounds(SolverGraphData data, {required double xPadding}) {
    var left = data.minX;
    var right = data.maxX;
    var bottom = data.minY;
    var top = data.maxY;
    if (left == right) {
      final padding = left.abs() > 1 ? left.abs() * .05 : 1.0;
      if ((left - padding).isFinite) left -= padding;
      if ((right + padding).isFinite) right += padding;
    }
    if (bottom == top) {
      final padding = bottom.abs() > 1 ? bottom.abs() * .05 : 1.0;
      if ((bottom - padding).isFinite) bottom -= padding;
      if ((top + padding).isFinite) top += padding;
    }
    final xSpan = (right - left).abs();
    final ySpan = (top - bottom).abs();
    minX = (left - xSpan * xPadding).isFinite ? left - xSpan * xPadding : left;
    maxX = (right + xSpan * xPadding).isFinite
        ? right + xSpan * xPadding
        : right;
    minY = (bottom - ySpan * .08).isFinite ? bottom - ySpan * .08 : bottom;
    maxY = (top + ySpan * .08).isFinite ? top + ySpan * .08 : top;
  }
  late final double minX;
  late final double maxX;
  late final double minY;
  late final double maxY;
}
