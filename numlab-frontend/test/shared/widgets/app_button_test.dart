import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:numlab_frontend/shared/widgets/widgets.dart';

import 'foundation_test_support.dart';

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('$brightness button callback, disabled and busy states', (
      tester,
    ) async {
      var calls = 0;
      Widget button({bool busy = false, bool enabled = true}) => foundationHost(
        AppButton(
          label: 'Calculate',
          onPressed: enabled ? () => calls++ : null,
          isLoading: busy,
        ),
        brightness: brightness,
      );
      await tester.pumpWidget(button());
      await tester.tap(find.text('Calculate'));
      expect(calls, 1);
      await tester.pumpWidget(button(enabled: false));
      await tester.tap(find.text('Calculate'));
      expect(calls, 1);
      await tester.pumpWidget(button(busy: true));
      await tester.tap(find.text('Calculate'));
      expect(calls, 1);
      expect(find.text('Calculate'), findsOneWidget);
      expect(find.byType(AppLoadingIndicator), findsOneWidget);
      await tester.pumpWidget(button());
      await tester.tap(find.text('Calculate'));
      expect(calls, 2);
    });

    testWidgets(
      '$brightness variants remain usable at narrow width and large text',
      (tester) async {
        tester.view.physicalSize = const Size(320, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          foundationHost(
            Column(
              children: [
                for (final variant in AppButtonVariant.values)
                  AppButton(
                    label: 'A long action label that wraps',
                    variant: variant,
                    icon: Icons.calculate,
                    onPressed: () {},
                  ),
              ],
            ),
            brightness: brightness,
            textScale: 2.5,
          ),
        );
        expect(tester.takeException(), isNull);
        for (final element in find.byType(AppButton).evaluate()) {
          expect(
            tester.getSize(find.byWidget(element.widget)).height,
            greaterThanOrEqualTo(48),
          );
        }
      },
    );

    testWidgets(
      '$brightness buttons expose labels and meet target/contrast guidelines',
      (tester) async {
        final semantics = tester.ensureSemantics();
        // Dispose before Flutter's end-of-test semantics verification.
        await tester.pumpWidget(
          foundationHost(
            Column(
              children: [
                AppButton(label: 'Run', onPressed: () {}),
                AppButton(
                  label: 'Reset',
                  onPressed: () {},
                  variant: AppButtonVariant.outlined,
                ),
                AppIconButton(
                  icon: Icons.close,
                  tooltip: 'Close panel',
                  onPressed: () {},
                ),
              ],
            ),
            brightness: brightness,
          ),
        );
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        semantics.dispose();
      },
    );
  }

  testWidgets('keyboard activation and focus do not dispatch extra callbacks', (
    tester,
  ) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    var calls = 0;
    await tester.pumpWidget(
      foundationHost(
        AppButton(label: 'Run', focusNode: focus, onPressed: () => calls++),
      ),
    );
    focus.requestFocus();
    await tester.pumpAndSettle();
    expect(focus.hasFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(calls, 1);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'busy button is announced as unavailable with its label retained',
    (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        foundationHost(
          AppButton(
            label: 'Save',
            onPressed: () {},
            isLoading: true,
          ),
        ),
      );
      final node = tester.getSemantics(find.byType(FilledButton));
      expect(node.flagsCollection.isButton, isTrue);
      expect(node.flagsCollection.isEnabled, isFalse);
      expect(find.text('Save'), findsOneWidget);
      handle.dispose();
    },
  );

  testWidgets('icon selection is controlled and loading blocks activation', (
    tester,
  ) async {
    var calls = 0;
    await tester.pumpWidget(
      foundationHost(
        AppIconButton(
          icon: Icons.star_border,
          selectedIcon: Icons.star,
          isSelected: true,
          tooltip: 'Favorite',
          onPressed: () => calls++,
        ),
      ),
    );
    expect(find.byIcon(Icons.star), findsOneWidget);
    await tester.tap(find.byType(IconButton));
    expect(calls, 1);
    await tester.pumpWidget(
      foundationHost(
        AppIconButton(
          icon: Icons.star_border,
          selectedIcon: Icons.star,
          isSelected: true,
          isLoading: true,
          tooltip: 'Favorite',
          onPressed: () => calls++,
        ),
      ),
    );
    await tester.tap(find.byType(IconButton));
    expect(calls, 1);
    expect(find.byType(AppLoadingIndicator), findsOneWidget);
  });

  testWidgets('buttons work beside bounded text in a Row', (tester) async {
    await tester.pumpWidget(
      foundationHost(
        Row(
          children: [
            const Expanded(child: Text('History summary')),
            AppButton(label: 'View all', onPressed: () {}),
          ],
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });
}
