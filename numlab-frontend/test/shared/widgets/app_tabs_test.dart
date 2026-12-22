import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:numlab_frontend/core/theme/app_motion.dart';
import 'package:numlab_frontend/shared/widgets/widgets.dart';

import 'foundation_test_support.dart';

void main() {
  for (final brightness in Brightness.values) {
    for (final reduced in [false, true]) {
      testWidgets(
        '$brightness tabs preserve content and honor reduced motion $reduced',
        (tester) async {
          TabController? controller;
          int? tapped;
          await tester.pumpWidget(
            foundationHost(
              DefaultTabController(
                length: 2,
                child: Builder(
                  builder: (context) {
                    controller = DefaultTabController.of(context);
                    return Column(
                      children: [
                        AppTabs(
                          labels: const ['Input', 'Graph'],
                          controller: controller!,
                          onTap: (value) => tapped = value,
                        ),
                        const SizedBox(
                          height: 100,
                          child: TabBarView(
                            children: [
                              Text('Input content'),
                              Text('Graph content'),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
              brightness: brightness,
              reducedMotion: reduced,
            ),
          );
          await tester.tap(find.text('Graph'));
          await tester.pump();
          expect(tapped, 1);
          expect(controller!.index, 1);
          if (reduced) expect(controller!.indexIsChanging, isFalse);
          await tester.pumpAndSettle();
          expect(find.text('Graph content'), findsOneWidget);
          await tester.pumpWidget(const SizedBox());
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets('scrolling tabs accommodate large text on narrow screens', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      foundationHost(
        DefaultTabController(
          length: 3,
          child: Builder(
            builder: (context) => AppTabs(
              labels: const ['Input', 'Graph', 'AI Explanation'],
              controller: DefaultTabController.of(context),
            ),
          ),
        ),
        textScale: 3,
      ),
    );
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.text('Graph'));
    await tester.tap(find.text('Graph'));
    await tester.pumpAndSettle();
    expect(tester.widget<AppTabs>(find.byType(AppTabs)).controller.index, 1);
  });

  testWidgets(
    'page transition primitive bypasses opacity motion when reduced',
    (tester) async {
      final animation = AnimationController(
        vsync: tester,
        duration: const Duration(milliseconds: 200),
      );
      final route = MaterialPageRoute<void>(
        builder: (_) => const Text('Destination'),
      );
      await tester.pumpWidget(
        foundationHost(
          Builder(
            builder: (context) =>
                const AppPageTransitionsBuilder().buildTransitions<void>(
                  route,
                  context,
                  animation,
                  const AlwaysStoppedAnimation(0),
                  const Text('Destination'),
                ),
          ),
          reducedMotion: true,
        ),
      );
      expect(find.text('Destination'), findsOneWidget);
      expect(find.byType(FadeTransition), findsNothing);
      await tester.pumpWidget(const SizedBox());
      route.dispose();
      animation.dispose();
    },
  );
}
