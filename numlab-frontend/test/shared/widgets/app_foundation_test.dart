import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:numlab_frontend/core/theme/theme.dart';
import 'package:numlab_frontend/shared/widgets/widgets.dart';

import 'foundation_test_support.dart';

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('$brightness cards and feedback resolve semantic surfaces', (
      tester,
    ) async {
      await tester.pumpWidget(
        foundationHost(
          const Column(
            children: [
              AppCard(selected: true, child: Text('Selected calculation')),
              AppNotice(
                status: AppStatus.error,
                title: 'Could not load',
                message: 'Try again.',
              ),
              AppBadge(label: 'Converged', status: AppStatus.success),
              AppStatePanel(
                title: 'No calculations',
                message: 'Your calculations will appear here.',
              ),
            ],
          ),
          brightness: brightness,
        ),
      );
      final context = tester.element(find.byType(AppCard));
      final scheme = Theme.of(context).colorScheme;
      expect(
        tester.widget<Card>(find.byType(Card)).color,
        scheme.primaryContainer,
      );
      final errorText = tester.widget<Text>(find.text('Try again.'));
      expect(
        errorText.style!.color,
        AppSemanticColors.of(context).error.foreground,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      '$brightness feedback and section actions wrap at 320px and 3x text',
      (tester) async {
        tester.view.physicalSize = const Size(320, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          foundationHost(
            Column(
              children: [
                AppSection(
                  title: 'A long section heading',
                  subtitle: 'Supporting context',
                  trailing: AppButton(label: 'View all', onPressed: () {}),
                  child: const AppBadge(
                    label: 'Maximum iterations reached',
                    status: AppStatus.warning,
                  ),
                ),
                AppNotice(
                  status: AppStatus.error,
                  message:
                      'The operation failed. Existing results remain available.',
                  action: AppButton(label: 'Retry', onPressed: () {}),
                ),
                AppStatePanel(
                  title: 'No saved results',
                  message: 'Start a calculation to see your results.',
                  action: AppButton(label: 'Explore methods', onPressed: () {}),
                ),
                const AppDivider(),
                const AppGap(),
              ],
            ),
            brightness: brightness,
            textScale: 3,
          ),
        );
        expect(tester.takeException(), isNull);
        expect(find.text('A long section heading'), findsOneWidget);
      },
    );

    testWidgets(
      '$brightness selection widgets emit callbacks without owning selection',
      (tester) async {
        int? selected;
        bool? filter;
        await tester.pumpWidget(
          foundationHost(
            Column(
              children: [
                AppSegmentedControl<int>(
                  value: 1,
                  segments: const [
                    ButtonSegment(value: 1, label: Text('Input')),
                    ButtonSegment(value: 2, label: Text('Settings')),
                  ],
                  onChanged: (value) => selected = value,
                ),
                AppFilterChip(
                  label: 'Integration',
                  selected: false,
                  onSelected: (value) => filter = value,
                ),
              ],
            ),
            brightness: brightness,
          ),
        );
        await tester.tap(find.text('Settings'));
        await tester.pumpAndSettle();
        expect(selected, 2);
        expect(
          tester
              .widget<SegmentedButton<int>>(find.byType(SegmentedButton<int>))
              .selected,
          {1},
        );
        await tester.tap(find.text('Integration'));
        expect(filter, isTrue);
        expect(
          tester.widget<FilterChip>(find.byType(FilterChip)).selected,
          isFalse,
        );
      },
    );
  }

  testWidgets('disabled selection does not dispatch changes', (tester) async {
    await tester.pumpWidget(
      foundationHost(
        const Column(
          children: [
            AppSegmentedControl<int>(
              value: 1,
              segments: [
                ButtonSegment(value: 1, label: Text('One')),
                ButtonSegment(value: 2, label: Text('Two')),
              ],
              onChanged: null,
            ),
            AppFilterChip(
              label: 'Unavailable',
              selected: false,
              onSelected: null,
            ),
          ],
        ),
      ),
    );
    final control = tester.widget<SegmentedButton<int>>(
      find.byType(SegmentedButton<int>),
    );
    expect(control.onSelectionChanged, isNull);
    await tester.tap(find.text('Two'));
    expect(control.selected, {1});
    expect(
      tester.widget<FilterChip>(find.byType(FilterChip)).onSelected,
      isNull,
    );
  });

  testWidgets(
    'large segmented labels remain reachable through horizontal scrolling',
    (tester) async {
      tester.view.physicalSize = const Size(320, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      int? selected;
      await tester.pumpWidget(
        foundationHost(
          AppSegmentedControl<int>(
            value: 1,
            segments: const [
              ButtonSegment(value: 1, label: Text('Problem input')),
              ButtonSegment(value: 2, label: Text('Numerical settings')),
            ],
            onChanged: (value) => selected = value,
          ),
          textScale: 3,
        ),
      );
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text('Numerical settings'));
      await tester.tap(find.text('Numerical settings'));
      expect(selected, 2);
    },
  );

  testWidgets(
    'card and recovery callbacks execute only on explicit activation',
    (tester) async {
      var calls = 0;
      await tester.pumpWidget(
        foundationHost(
          Column(
            children: [
              AppCard(
                onTap: () => calls++,
                child: const Text('Open calculation'),
              ),
              AppStatePanel(
                title: 'Unavailable',
                message: 'Please retry.',
                status: AppStatus.error,
                action: AppButton(label: 'Retry', onPressed: () => calls++),
              ),
            ],
          ),
        ),
      );
      expect(calls, 0);
      await tester.tap(find.text('Open calculation'));
      expect(calls, 1);
      await tester.tap(find.text('Retry'));
      expect(calls, 2);
    },
  );

  testWidgets('navigation primitives do not perform implicit routing', (
    tester,
  ) async {
    int? selected;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          appBar: const AppAppBar(title: 'NumLab AI'),
          bottomNavigationBar: AppNavigationBar(
            selectedIndex: 0,
            onDestinationSelected: (value) => selected = value,
            destinations: const [
              NavigationDestination(icon: Icon(Icons.home), label: 'Home'),
              NavigationDestination(
                icon: Icon(Icons.history),
                label: 'History',
              ),
            ],
          ),
        ),
      ),
    );
    await tester.tap(find.text('History'));
    expect(selected, 1);
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      0,
    );
    expect(find.text('NumLab AI'), findsOneWidget);
  });
}
