import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:numlab_frontend/core/error/failures.dart';
import 'package:numlab_frontend/core/theme/theme.dart';
import 'package:numlab_frontend/features/explanations/domain/entities/ai_explanation_result.dart';
import 'package:numlab_frontend/features/explanations/presentation/bloc/bloc.dart';
import 'package:numlab_frontend/features/explanations/presentation/widgets/explanation_content.dart';
import 'package:numlab_frontend/features/explanations/presentation/widgets/workspace_explanation_panel.dart';

void main() {
  Future<void> mount(
    WidgetTester tester,
    ExplanationState state, {
    bool dark = false,
    double scale = 1,
    VoidCallback? request,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
        home: MediaQuery(
          data: MediaQueryData(
            textScaler: TextScaler.linear(scale),
            disableAnimations: true,
          ),
          child: Scaffold(
            body: SingleChildScrollView(
              child: WorkspaceExplanationPanel(
                state: state,
                onRequest: request,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  for (final dark in [false, true]) {
    testWidgets('idle requires explicit request ${dark ? 'dark' : 'light'}', (
      tester,
    ) async {
      var calls = 0;
      await mount(
        tester,
        const ExplanationInitial(),
        dark: dark,
        request: () => calls++,
      );
      expect(calls, 0);
      await tester.tap(find.text('Generate explanation'));
      expect(calls, 1);
      expect(find.byType(TextField), findsNothing);
    });
    testWidgets(
      'reduced motion loading and real slow feedback ${dark ? 'dark' : 'light'}',
      (tester) async {
        await mount(tester, const ExplanationLoading(isSlow: true), dark: dark);
        expect(
          find.byKey(const Key('explanation_loading_indicator')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('explanation_slow_message')),
          findsOneWidget,
        );
        expect(find.byType(CircularProgressIndicator), findsNothing);
        expect(find.text('Cancel'), findsNothing);
      },
    );
    for (final cached in [null, false, true]) {
      testWidgets('explicit cache evidence $cached ${dark ? 'dark' : 'light'}', (
        tester,
      ) async {
        await mount(
          tester,
          ExplanationSuccess(
            explanation: AiExplanationResult(
              explanation:
                  '# Overview\nThe **solver** computed this result.\n\n`x = 2`\n\n'
                  r'$x_0 + y^2$',
              cached: cached,
              focus: '',
            ),
          ),
          dark: dark,
        );
        expect(
          find.text('Cached'),
          findsNothing,
        );
        expect(
          find.text('Fresh'),
          findsNothing,
        );
        expect(find.byKey(const Key('explanation_model_chip')), findsNothing);
        expect(find.byKey(const Key('explanation_focus_chip')), findsNothing);
        expect(find.byType(SelectionArea), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }

  for (final seconds in [null, 45]) {
    testWidgets('rate limit cooldown evidence $seconds, manual retry only', (
      tester,
    ) async {
      var retries = 0;
      await mount(
        tester,
        ExplanationFailure(
          failure: RateLimitFailure(
            message: 'Quota reached',
            retryAfterSeconds: seconds,
          ),
        ),
        request: () => retries++,
      );
      await tester.pump(const Duration(minutes: 1));
      expect(retries, 0);
      expect(find.text('Quota reached'), findsOneWidget);
      expect(
        find.textContaining(
          seconds == null ? 'No retry time was provided' : '45 seconds',
        ),
        findsOneWidget,
      );
      await tester.ensureVisible(find.text('Retry'));
      await tester.tap(find.text('Retry'));
      expect(retries, 1);
    });
  }

  testWidgets(
    'empty content offers retry and hides technical metadata',
    (tester) async {
      await mount(
        tester,
        const ExplanationSuccess(
          explanation: AiExplanationResult(
            explanation: '',
            model: 'model',
            method: 'Method',
            status: 'failed',
            totalTokens: 123,
            requestId: 'request',
            timestamp: 'time',
          ),
        ),
        request: () {},
      );
      expect(find.text('No explanation text was returned.'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      expect(find.text('Tokens: 123'), findsNothing);
      expect(find.textContaining('Request: request'), findsNothing);
      expect(find.textContaining('Method: Method'), findsNothing);
    },
  );

  testWidgets('long explanation at 320px, 3x scale is scrollable to the end', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final content =
        '${List.filled(100, '## Method\nExplanation with `x = 2`.\n').join('\n')}\nEND OF EXPLANATION';
    await mount(
      tester,
      ExplanationSuccess(
        explanation: AiExplanationResult(explanation: content),
      ),
      dark: true,
      scale: 3,
    );
    final text = tester.widget<ExplanationContent>(
      find.byType(ExplanationContent),
    );
    expect(text.content, endsWith('END OF EXPLANATION'));
    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(0, -1000000),
    );
    await tester.pumpAndSettle();
    final position = tester
        .state<ScrollableState>(find.byType(Scrollable))
        .position;
    expect(position.pixels, greaterThan(0));
    expect(position.pixels, closeTo(position.maxScrollExtent, .01));
    expect(tester.takeException(), isNull);
  });
}
