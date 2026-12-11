
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:numlab_frontend/core/theme/theme.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/result/result_number_formatter.dart';
import 'package:numlab_frontend/shared/widgets/widgets.dart';

class DataPointsTable extends StatelessWidget {
  const DataPointsTable({
    required this.method,
    required this.iterations,
    super.key,
  });

  final String method;
  final List<dynamic> iterations;

  @override
  Widget build(BuildContext context) {
    final rows = <Map<dynamic, dynamic>>[
      for (final iteration in iterations)
        if (iteration is Map) Map<dynamic, dynamic>.from(iteration),
    ];
    if (rows.isEmpty) return const SizedBox.shrink();
    final interpolation =
        method.toLowerCase().contains('interpol') ||
        rows.any((row) => row.containsKey('term') || row['phase'] == 'term');
    final columns = _columns(rows, interpolation);
    final title = interpolation ? 'Computed values' : 'Data points';
    return AppSection(
      title: title,
      subtitle: 'Key numeric values from each calculation step.',
      child: AppCard(
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            _row(context, columns, null, header: true),
            const Divider(height: 1),
            SizedBox(
              height: math.min(420, math.max(72, rows.length * 48)).toDouble(),
              child: ListView.separated(
                key: const PageStorageKey('workspace_data_points_rows'),
                primary: false,
                itemCount: rows.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (context, index) => _row(
                  context,
                  columns,
                  rows[index],
                  index: index,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(
    BuildContext context,
    List<String> columns,
    Map<dynamic, dynamic>? values, {
    bool header = false,
    int? index,
  }) {
    final style = header
        ? Theme.of(context).textTheme.labelMedium
        : Theme.of(context).textTheme.bodySmall;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.sm,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var columnIndex = 0; columnIndex < columns.length; columnIndex++)
            Expanded(
              flex: columnIndex == 0 ? 2 : 3,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
                child: Text(
                  header
                      ? ResultNumberFormatter.formatKeyLabel(
                          columns[columnIndex],
                        )
                      : _cellValue(columns[columnIndex], values, index),
                  style: style,
                  softWrap: true,
                ),
              ),
            ),
        ],
      ),
    );
  }

  static String _cellValue(
    String column,
    Map<dynamic, dynamic>? row,
    int? index,
  ) {
    if (column == 'iteration' || column == 'term') {
      return ResultNumberFormatter.format(
        row?[column] ?? (index == null ? '—' : index + 1),
      );
    }
    final point = row?['point'];
    if ((column == 'x' || column == 'y') && point is Map) {
      final pointMap = Map<dynamic, dynamic>.from(point);
      return ResultNumberFormatter.format(pointMap[column]);
    }
    if (row == null || !row.containsKey(column) || row[column] == null) {
      return '—';
    }
    return ResultNumberFormatter.format(row[column]);
  }

  static List<String> _columns(
    List<Map<dynamic, dynamic>> rows,
    bool interpolation,
  ) {
    final preferred = interpolation
        ? const ['term', 'x', 'y', 'termContribution', 'value']
        : const [
            'iteration',
            'step',
            'x',
            'c',
            'fX',
            'fC',
            'xNext',
            'error',
            'y',
            'yNext',
          ];
    final columns = <String>[];
    for (final key in preferred) {
      if (key == 'step' && columns.contains('iteration')) continue;
      if (rows.any(
        (row) => row.containsKey(key) || (key == 'x' && row['point'] is Map),
      )) {
        columns.add(key);
      }
      if (columns.length == 4) break;
    }
    if (columns.isEmpty) columns.add(interpolation ? 'term' : 'iteration');
    if (columns.length == 1) columns.add('value');
    return columns;
  }
}
