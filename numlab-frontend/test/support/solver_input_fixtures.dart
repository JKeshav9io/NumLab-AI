import 'package:numlab_frontend/features/solvers/domain/models/models.dart';

/// Explicit, valid input examples; no numerical computation is performed here.
Map<String, dynamic> solverInputFixture(SolverMethodConfig method) =>
    switch (method.category) {
      SolverCategory.rootFinding => {
        'equation': 'x^2 - 2',
        if (method.id == 'newton-raphson')
          'initialGuess': 1.5
        else if (method.id == 'secant') ...{
          'firstGuess': 1,
          'secondGuess': 2,
        } else ...{
          'lowerBound': 1,
          'upperBound': 2,
        },
      },
      SolverCategory.linearAlgebra => {
        'matrix': [
          [4, 1],
          [1, 3],
        ],
        'constants': [9, 7],
      },
      SolverCategory.interpolation => {
        'points': _points,
        'targetX': 2,
      },
      SolverCategory.ode => {
        'equation': 'x + y',
        'x0': 0,
        'y0': 1,
        'h': 0.1,
        'steps': 4,
      },
      SolverCategory.integration => {
        'equation': 'x^2',
        'lowerBound': 0,
        'upperBound': 1,
        if (method.id != 'gauss-legendre') 'subintervals': 6,
      },
      SolverCategory.differentiation => {
        if (method.id == 'function-finite-difference') ...{
          'equation': 'x^2',
          'h': 0.1,
        } else
          'points': _points,
        'targetX': 2,
      },
    };

const _points = [
  {'x': 0, 'y': 1},
  {'x': 1, 'y': 2},
  {'x': 2, 'y': 5},
  {'x': 3, 'y': 10},
  {'x': 4, 'y': 17},
];

String solverInputText(SolverInputFieldConfig field, dynamic value) {
  return switch (field.type) {
    SolverInputFieldType.matrix =>
      (value as List<List<int>>).map((row) => row.join(' ')).join('; '),
    SolverInputFieldType.vector => (value as List<int>).join(', '),
    SolverInputFieldType.pointList =>
      (value as List<Map<String, int>>)
          .map((point) => '${point['x']}, ${point['y']}')
          .join('\n'),
    _ => value.toString(),
  };
}
