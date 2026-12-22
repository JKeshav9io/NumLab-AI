import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:numlab_frontend/core/error/failures.dart';
import 'package:numlab_frontend/features/explanations/domain/entities/ai_explanation_result.dart';
import 'package:numlab_frontend/features/explanations/presentation/bloc/bloc.dart';
import 'package:numlab_frontend/features/solvers/domain/entities/solver_result.dart';
import 'package:numlab_frontend/features/solvers/domain/models/models.dart';
import 'package:numlab_frontend/features/solvers/presentation/bloc/bloc.dart';
import 'package:numlab_frontend/features/solvers/presentation/bloc/workspace_view_bloc.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/charts/solver_graph_panel.dart';

import '../../../../support/solver_ui_support.dart';
import '../../../../support/workspace_test_support.dart';

void main() {
  testWidgets('Results tab fits its label on one line at 360 px', (
    tester,
  ) async {
    final harness = WorkspaceHarness();
    addTearDown(() => harness.dispose(tester));
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await harness.mount(tester);

    final label = tester.renderObject<RenderParagraph>(find.text('Results'));
    expect(
      label.getBoxesForSelection(
        const TextSelection(baseOffset: 0, extentOffset: 7),
      ),
      hasLength(1),
    );
  });

  testWidgets('automatic Results selection stays visible at 3x text', (
    tester,
  ) async {
    final harness = WorkspaceHarness();
    addTearDown(() => harness.dispose(tester));
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await harness.mount(tester, scale: 3);
    await harness.solve(tester);
    expect(
      tester
          .widget<SegmentedButton<WorkspaceView>>(
            find.byType(SegmentedButton<WorkspaceView>),
          )
          .selected,
      {WorkspaceView.results},
    );
    final label = find.descendant(
      of: find.byKey(const Key('workspace_tabs')),
      matching: find.text('Results'),
    );
    final rect = tester.getRect(label);
    expect(rect.left, greaterThanOrEqualTo(0));
    expect(rect.right, lessThanOrEqualTo(320));
    expect(tester.takeException(), isNull);
  });
  for (final category in SolverCategory.values) {
    testWidgets(
      '${category.displayName} solve enters Results; input survives view switching',
      (tester) async {
        final harness = WorkspaceHarness();
        addTearDown(() => harness.dispose(tester));
        final method = SolverMethodRegistry.getByCategory(category).first;
        await harness.mount(tester, methodId: method.id);
        await harness.solve(tester);
        final config = harness.form.state.config;
        final values = Map<String, dynamic>.of(harness.form.state.values);
        expect(find.byKey(const Key('solver_result_view')), findsOneWidget);
        expect(find.byType(SolverGraphPanel), findsNothing);
        for (final label in [
          'Graph',
          'Results',
          'Input',
          'Results',
          'AI',
          'Graph',
          'Results',
        ]) {
          await selectWorkspaceView(tester, label);
        }
        expect(harness.solverRepository.requests, hasLength(1));
        expect(harness.aiRepository.requests, isEmpty);
        expect(identical(harness.form.state.result, harness.result), isTrue);
        expect(identical(harness.form.state.config, config), isTrue);
        expect(harness.form.state.values, values);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'raw input controller, graph elements and scroll positions survive tabs',
    (tester) async {
      final harness = WorkspaceHarness();
      addTearDown(() => harness.dispose(tester));
      tester.view.physicalSize = const Size(390, 600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await harness.mount(tester);
      await enterSolverValue(tester, 'equation', 'x^2 - 2');
      await enterSolverValue(tester, 'lowerBound', '0.');
      await enterSolverValue(tester, 'upperBound', '2.');
      final controller = solverController(tester, 'lowerBound');
      harness.form.add(const SolverFormSubmitted());
      await tester.pumpAndSettle();
      expect(harness.solverRepository.requests, hasLength(1));
      await selectWorkspaceView(tester, 'Graph');
      final element = tester.element(find.byType(LineChart));
      final state = tester.state(find.byType(LineChart));
      final graphScroll = find.byKey(
        const PageStorageKey('workspace_graph_scroll'),
      );
      final position = tester
          .state<ScrollableState>(
            find
                .descendant(of: graphScroll, matching: find.byType(Scrollable))
                .first,
          )
          .position;
      await tester.drag(graphScroll, const Offset(0, -100));
      await tester.pumpAndSettle();
      final offset = position.pixels;
      expect(offset, greaterThan(0));
      await selectWorkspaceView(tester, 'Input');
      expect(
        identical(solverController(tester, 'lowerBound'), controller),
        isTrue,
      );
      expect(controller.text, '0.');
      await selectWorkspaceView(tester, 'Graph');
      expect(
        identical(tester.element(find.byType(LineChart)), element),
        isTrue,
      );
      expect(identical(tester.state(find.byType(LineChart)), state), isTrue);
      expect(position.pixels, offset);
      expect(harness.solverRepository.requests, hasLength(1));
    },
  );

  testWidgets(
    'AI pending, slow, failure and manual retry remain independent of result',
    (tester) async {
      final harness = WorkspaceHarness();
      addTearDown(() => harness.dispose(tester));
      await harness.mount(tester);
      await harness.solve(tester);
      await selectWorkspaceView(tester, 'AI');
      expect(harness.aiRepository.requests, isEmpty);
      final generate = find.byKey(const Key('explain_with_ai_button'));
      await tester.ensureVisible(generate);
      await tester.tap(generate);
      await tester.tap(generate);
      await tester.pump();
      expect(harness.aiRepository.requests, hasLength(1));
      expect(
        identical(harness.aiRepository.requests.single.result, harness.result),
        isTrue,
      );
      expect(harness.aiRepository.requests.single.focus, 'steps');
      expect(harness.aiRepository.requests.single.graph, isNull);
      await selectWorkspaceView(tester, 'Graph');
      await tester.pump(const Duration(seconds: 5));
      await selectWorkspaceView(tester, 'Results');
      expect(find.byKey(const Key('solver_result_root')), findsOneWidget);
      await selectWorkspaceView(tester, 'AI');
      expect(find.byKey(const Key('explanation_slow_message')), findsOneWidget);
      harness.aiRepository.pending.single.complete(
        const Left(ServerFailure(message: 'Provider unavailable')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Provider unavailable'), findsOneWidget);
      await selectWorkspaceView(tester, 'Graph');
      expect(find.byType(LineChart), findsOneWidget);
      await selectWorkspaceView(tester, 'Results');
      expect(identical(harness.form.state.result, harness.result), isTrue);
      await selectWorkspaceView(tester, 'AI');
      await tester.pump(const Duration(minutes: 1));
      expect(harness.aiRepository.requests, hasLength(1));
      final retry = find.byKey(const Key('explanation_retry_button'));
      await tester.ensureVisible(retry);
      await tester.pumpAndSettle();
      await tester.tap(retry);
      await tester.tap(retry);
      await tester.pump();
      expect(harness.aiRepository.requests, hasLength(2));
      harness.aiRepository.pending.last.complete(
        const Right(
          AiExplanationResult(
            explanation: '# Explanation\nVerified steps.',
            cached: true,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final content = tester.element(
        find.byKey(const Key('solver_ai_explanation_text')),
      );
      for (final label in ['Graph', 'Results', 'AI']) {
        await selectWorkspaceView(tester, label);
      }
      expect(
        identical(
          tester.element(find.byKey(const Key('solver_ai_explanation_text'))),
          content,
        ),
        isTrue,
      );
      expect(find.text('Cached'), findsNothing);
      expect(harness.aiRepository.requests, hasLength(2));
      expect(harness.solverRepository.requests, hasLength(1));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'method switch invalidates pending AI without accepting stale content',
    (tester) async {
      final harness = WorkspaceHarness();
      addTearDown(() => harness.dispose(tester));
      await harness.mount(tester);
      await harness.solve(tester);
      await selectWorkspaceView(tester, 'AI');
      await tester.tap(find.byKey(const Key('explain_with_ai_button')));
      await tester.pump();
      harness.form.add(
        const SolverFormMethodSwitched(solverId: 'newton-raphson'),
      );
      await tester.pump();
      harness.aiRepository.pending.single.complete(
        const Right(AiExplanationResult(explanation: 'Stale response')),
      );
      await tester.pumpAndSettle();
      expect(harness.form.state.result, isNull);
      expect(find.byKey(const Key('field_initialGuess')), findsOneWidget);
      expect(find.text('Stale response'), findsNothing);
      // A supplied BLoC is borrowed, not closed by the view, as before.
      expect(harness.explanation.isClosed, isFalse);
      expect(harness.explanation.state, isA<ExplanationInitial>());
    },
  );

  testWidgets(
    'AI payload cap is surfaced without losing a large numerical result',
    (tester) async {
      final harness = WorkspaceHarness(
        result: SolverResult(
          method: 'Method',
          finalAnswer: const {'root': 2},
          iterations: List.generate(201, (index) => {'iteration': index}),
        ),
      );
      addTearDown(() => harness.dispose(tester));
      await harness.mount(tester);
      await harness.solve(tester);
      await selectWorkspaceView(tester, 'AI');
      await tester.tap(find.byKey(const Key('explain_with_ai_button')));
      await tester.pumpAndSettle();
      expect(find.textContaining('max 200 iterations'), findsOneWidget);
      expect(harness.aiRepository.requests, isEmpty);
      await selectWorkspaceView(tester, 'Results');
      expect(harness.form.state.result!.iterations, hasLength(201));
      expect(find.byKey(const Key('solver_result_root')), findsOneWidget);
    },
  );

  for (final dark in [false, true]) {
    testWidgets(
      'empty workspace, selected semantics and keyboard at 320px ${dark ? 'dark' : 'light'}',
      (tester) async {
        final harness = WorkspaceHarness();
        addTearDown(() => harness.dispose(tester));
        tester.view.physicalSize = const Size(320, 568);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await harness.mount(tester, dark: dark, keyboard: 240, scale: 2);
        await selectWorkspaceView(tester, 'Results');
        expect(find.text('No result to display'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.ensureVisible(find.text('Go to Input'));
        await tester.tap(find.text('Go to Input'));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('dynamic_solver_form')), findsOneWidget);
        expect(harness.aiRepository.requests, isEmpty);
        expect(harness.solverRepository.requests, isEmpty);
      },
    );
  }
}
