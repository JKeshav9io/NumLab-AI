import 'package:flutter/material.dart';
import 'package:flutter_math_fork/flutter_math.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:numlab_frontend/core/theme/theme.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/result/solver_final_answer_view.dart';
import 'package:numlab_frontend/shared/widgets/math/math_expression.dart';
import 'package:numlab_frontend/shared/widgets/math/math_markdown.dart';
import 'package:numlab_frontend/shared/widgets/math/matrix_view.dart';

void main() {
  test(
    'scientific values retain magnitude and become correct exponents in math',
    () {
      expect(MathExpression.number(1e-25), r'1\times 10^{-25}');
      expect(SolverFinalAnswerView.formatValue(1e20), 1e20.toString());
      expect(SolverFinalAnswerView.formatValue(1e308), 1e308.toString());
      expect(SolverFinalAnswerView.formatValue(1e-25), '1e-25');
    },
  );
  for (final expression in [
    r'\frac{1}{2}',
    'x_{n+1}=x_n^2',
    r'\sqrt{2}+\alpha',
    r'\begin{bmatrix}1&2\\3&4\end{bmatrix}',
    r'\left[\begin{array}{cc|c}1&2&3\\0&1&2\end{array}\right]',
    r'\begin{aligned}x+y&=3\\x-y&=1\end{aligned}',
  ]) {
    for (final dark in [false, true]) {
      testWidgets(
        'typesets $expression ${dark ? 'dark' : 'light'} at 320px and 3x text',
        (tester) async {
          tester.view.physicalSize = const Size(320, 800);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          await tester.pumpWidget(
            MaterialApp(
              theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
              home: MediaQuery(
                data: const MediaQueryData(
                  size: Size(320, 800),
                  textScaler: TextScaler.linear(3),
                ),
                child: Scaffold(
                  body: SingleChildScrollView(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: MathMarkdown(
                        content: 'Equation: \\[$expression\\]',
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          expect(find.byType(Math), findsOneWidget);
          expect(find.text('Equation unavailable.'), findsNothing);
          expect(find.textContaining(expression), findsNothing);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets('every partial matrix prefix is safe during streaming', (
    tester,
  ) async {
    const source = r'\[\begin{bmatrix}1&2\\3&4\end{bmatrix}\]';
    for (var end = 1; end <= source.length; end++) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MathMarkdown(
              content: source.substring(0, end),
              isStreaming: true,
            ),
          ),
        ),
      );
      expect(find.textContaining(r'\begin'), findsNothing);
      expect(tester.takeException(), isNull);
    }
    expect(find.byType(Math), findsOneWidget);
    expect(find.text('Equation unavailable.'), findsNothing);
  });

  testWidgets(
    'augmented matrices keep constants separate and highlight the pivot',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: MatrixView(
              rows: [
                [1, 2],
                [0, 4],
              ],
              constants: [3, 8],
              pivotRow: 1,
              pivotColumn: 1,
            ),
          ),
        ),
      );
      expect(find.byType(Math), findsNWidgets(6));
      final pivot = tester.widget<Container>(
        find.byKey(const Key('matrix_cell_1_1')),
      );
      expect(pivot.color, isNotNull);
      expect(
        tester
            .widget<Container>(find.byKey(const Key('matrix_cell_0_1')))
            .color,
        isNull,
      );
      expect(find.byKey(const Key('matrix_constant_1')), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
