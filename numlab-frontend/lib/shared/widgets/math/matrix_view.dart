import 'package:flutter/material.dart';
import 'package:numlab_frontend/core/theme/theme.dart';
import 'package:numlab_frontend/shared/widgets/math/math_expression.dart';

/// Aligned, horizontally scrollable matrices with an optional augmented column.
class MatrixView extends StatelessWidget {
  const MatrixView({
    required this.rows,
    this.constants,
    this.pivotRow,
    this.pivotColumn,
    super.key,
  });
  final List<List<num>> rows;
  final List<num>? constants;
  final int? pivotRow;
  final int? pivotColumn;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: CustomPaint(
        key: const Key('matrix_brackets'),
        painter: _MatrixBrackets(colors.onSurface),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.xs,
          ),
          child: Table(
            defaultColumnWidth: const IntrinsicColumnWidth(),
            defaultVerticalAlignment: TableCellVerticalAlignment.middle,
            children: [
              for (var row = 0; row < rows.length; row++)
                TableRow(
                  children: [
                    for (var col = 0; col < rows[row].length; col++)
                      Container(
                        key: Key('matrix_cell_${row}_$col'),
                        padding: const EdgeInsets.all(AppSpacing.sm),
                        color: row == pivotRow && col == pivotColumn
                            ? colors.primaryContainer
                            : null,
                        child: MathExpression(
                          tex: MathExpression.number(rows[row][col]),
                        ),
                      ),
                    if (constants != null && row < constants!.length)
                      Container(
                        key: Key('matrix_constant_$row'),
                        padding: const EdgeInsets.all(AppSpacing.sm),
                        decoration: BoxDecoration(
                          border: Border(
                            left: BorderSide(color: colors.outline),
                          ),
                        ),
                        child: MathExpression(
                          tex: MathExpression.number(constants![row]),
                        ),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Square bracket caps distinguish a matrix from a determinant's vertical bars.
class _MatrixBrackets extends CustomPainter {
  const _MatrixBrackets(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final path = Path()
      ..moveTo(8, 1)
      ..lineTo(1, 1)
      ..lineTo(1, size.height - 1)
      ..lineTo(8, size.height - 1)
      ..moveTo(size.width - 8, 1)
      ..lineTo(size.width - 1, 1)
      ..lineTo(size.width - 1, size.height - 1)
      ..lineTo(size.width - 8, size.height - 1);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_MatrixBrackets oldDelegate) => oldDelegate.color != color;
}
