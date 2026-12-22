import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:numlab_frontend/core/theme/theme.dart';
import 'package:numlab_frontend/shared/widgets/widgets.dart';

import 'foundation_test_support.dart';

void main() {
  for (final brightness in Brightness.values) {
    testWidgets(
      '$brightness modal opens explicitly and returns a result once',
      (tester) async {
        bool? result;
        var completed = 0;
        await tester.pumpWidget(
          foundationHost(
            Builder(
              builder: (context) => AppButton(
                label: 'Open dialog',
                onPressed: () => unawaited(
                  showAppDialog<bool>(
                    context: context,
                    builder: (dialogContext) => AppDialog(
                      title: 'Confirm action',
                      content: const Text(
                        'Review the action before continuing.',
                      ),
                      actions: [
                        AppButton(
                          label: 'Confirm',
                          onPressed: () =>
                              Navigator.of(dialogContext).pop(true),
                        ),
                      ],
                    ),
                  ).then((value) {
                    result = value;
                    completed++;
                  }),
                ),
              ),
            ),
            brightness: brightness,
          ),
        );
        expect(find.byType(AppDialog), findsNothing);
        await tester.tap(find.text('Open dialog'));
        await tester.pumpAndSettle();
        expect(find.text('Confirm action'), findsOneWidget);
        await tester.tap(find.text('Confirm'));
        await tester.pumpAndSettle();
        expect(result, isTrue);
        expect(completed, 1);
        expect(find.byType(AppDialog), findsNothing);
      },
    );

    testWidgets(
      '$brightness bottom sheet scrolls above keyboard and returns safely',
      (tester) async {
        tester.view.physicalSize = const Size(320, 700);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetViewInsets);
        String? result;
        await tester.pumpWidget(
          foundationHost(
            Builder(
              builder: (context) => AppButton(
                label: 'Open sheet',
                onPressed: () => unawaited(
                  showAppBottomSheet<String>(
                    context: context,
                    builder: (sheetContext) => AppBottomSheet(
                      title: 'Input options',
                      onClose: () => Navigator.of(sheetContext).pop('closed'),
                      child: const Column(
                        children: [
                          AppTextField(label: 'Notes'),
                          Text('Additional context'),
                        ],
                      ),
                    ),
                  ).then((value) => result = value),
                ),
              ),
            ),
            brightness: brightness,
          ),
        );
        await tester.tap(find.text('Open sheet'));
        await tester.pumpAndSettle();
        tester.view.viewInsets = const FakeViewPadding(bottom: 250);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(
          tester.getBottomLeft(find.byType(AppBottomSheet)).dy,
          lessThanOrEqualTo(450),
        );
        await tester.tap(find.byTooltip('Close'));
        await tester.pumpAndSettle();
        expect(result, 'closed');
      },
    );

    testWidgets(
      '$brightness reduced motion produces immediate content and static loading',
      (tester) async {
        Widget host(String text) => foundationHost(
          Column(
            children: [
              const AppLoadingIndicator(label: 'Generating explanation'),
              AppContentTransition(child: Text(text, key: ValueKey(text))),
              const AppExpandCollapse(expanded: true, child: Text('Options')),
            ],
          ),
          brightness: brightness,
          reducedMotion: true,
        );
        await tester.pumpWidget(host('First'));
        expect(find.byType(CircularProgressIndicator), findsNothing);
        expect(find.byIcon(Icons.hourglass_top), findsOneWidget);
        expect(
          tester
              .widget<AnimatedSwitcher>(find.byType(AnimatedSwitcher))
              .duration,
          Duration.zero,
        );
        expect(
          tester.widget<AnimatedSize>(find.byType(AnimatedSize)).duration,
          Duration.zero,
        );
        await tester.pumpWidget(host('Second'));
        await tester.pump();
        expect(find.text('First'), findsNothing);
        expect(find.text('Second'), findsOneWidget);
        expect(tester.binding.hasScheduledFrame, isFalse);
      },
    );
  }

  testWidgets('dialog content and actions remain usable at large text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      foundationHost(
        Builder(
          builder: (context) => AppButton(
            label: 'Open',
            onPressed: () => unawaited(
              showAppDialog<void>(
                context: context,
                builder: (dialogContext) => AppDialog(
                  title: 'A longer confirmation title',
                  content: const Text(
                    'Read the complete description before confirming this action.',
                  ),
                  actions: [
                    AppButton(
                      label: 'Cancel',
                      variant: AppButtonVariant.text,
                      onPressed: () => Navigator.of(dialogContext).pop(),
                    ),
                    AppButton(
                      label: 'Continue',
                      onPressed: () => Navigator.of(dialogContext).pop(),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        textScale: 2.5,
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.text('Cancel'));
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.byType(AppDialog), findsNothing);
  });

  testWidgets('collapsed content is removed from focus and semantics', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    Widget host({required bool expanded}) => foundationHost(
      AppExpandCollapse(
        expanded: expanded,
        child: AppButton(label: 'Hidden action', onPressed: () {}),
      ),
    );
    await tester.pumpWidget(host(expanded: true));
    expect(find.text('Hidden action'), findsOneWidget);
    await tester.pumpWidget(host(expanded: false));
    await tester.pumpAndSettle();
    expect(find.text('Hidden action'), findsNothing);
    expect(find.bySemanticsLabel('Hidden action'), findsNothing);
    handle.dispose();
  });

  testWidgets(
    'outgoing content cannot receive duplicate taps during a transition',
    (tester) async {
      var calls = 0;
      Widget host(int id) => foundationHost(
        AppContentTransition(
          child: AppButton(
            key: ValueKey(id),
            label: 'Action $id',
            onPressed: () => calls++,
          ),
        ),
      );
      await tester.pumpWidget(host(1));
      await tester.pumpWidget(host(2));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.text('Action 2'));
      expect(calls, 1);
      expect(
        tester
            .widgetList<IgnorePointer>(find.byType(IgnorePointer))
            .any((widget) => widget.ignoring),
        isTrue,
      );
      await tester.pumpAndSettle();
      expect(find.text('Action 1'), findsNothing);
    },
  );

  testWidgets('reduced-motion dialog and sheet styles have zero duration', (
    tester,
  ) async {
    AnimationStyle? style;
    await tester.pumpWidget(
      foundationHost(
        Builder(
          builder: (context) {
            style = AppMotion.style(context);
            return const SizedBox();
          },
        ),
        reducedMotion: true,
      ),
    );
    expect(style!.duration, Duration.zero);
    expect(style!.reverseDuration, Duration.zero);
  });

  testWidgets('accessible navigation also disables foundation motion', (
    tester,
  ) async {
    Duration? duration;
    await tester.pumpWidget(
      foundationHost(
        MediaQuery(
          data: const MediaQueryData(accessibleNavigation: true),
          child: Builder(
            builder: (context) {
              duration = AppMotion.duration(context);
              return const AppLoadingIndicator();
            },
          ),
        ),
      ),
    );
    expect(duration, Duration.zero);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });
}
