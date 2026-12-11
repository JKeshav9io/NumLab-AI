import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:numlab_frontend/core/theme/theme.dart';

double contrast(Color foreground, Color background) {
  final a = foreground.computeLuminance();
  final b = background.computeLuminance();
  return (a > b ? a + 0.05 : b + 0.05) / (a > b ? b + 0.05 : a + 0.05);
}

void main() {
  test('mockup palette resolves through existing theme entry points', () {
    expect(AppTheme.lightTheme.brightness, Brightness.light);
    expect(AppTheme.darkTheme.brightness, Brightness.dark);
    expect(AppTheme.lightTheme.colorScheme.primary, const Color(0xFF027676));
    expect(AppTheme.darkTheme.colorScheme.primary, const Color(0xFF37FCFA));
    expect(AppTheme.darkTheme.scaffoldBackgroundColor, const Color(0xFF06131D));
  });

  test('theme change preserves control geometry and typography scale', () {
    final light = AppTheme.lightTheme;
    final dark = AppTheme.darkTheme;
    expect(
      light.filledButtonTheme.style!.minimumSize,
      dark.filledButtonTheme.style!.minimumSize,
    );
    expect(
      light.filledButtonTheme.style!.padding,
      dark.filledButtonTheme.style!.padding,
    );
    expect(
      light.filledButtonTheme.style!.shape,
      dark.filledButtonTheme.style!.shape,
    );
    expect(
      light.inputDecorationTheme.contentPadding,
      dark.inputDecorationTheme.contentPadding,
    );
    expect(
      light.inputDecorationTheme.focusedBorder!.dimensions,
      dark.inputDecorationTheme.focusedBorder!.dimensions,
    );
    expect(light.appBarTheme.toolbarHeight, dark.appBarTheme.toolbarHeight);
    expect(light.navigationBarTheme.height, dark.navigationBarTheme.height);
    expect(
      light.textTheme.bodyLarge!.fontSize,
      dark.textTheme.bodyLarge!.fontSize,
    );
    expect(
      light.textTheme.titleLarge!.height,
      dark.textTheme.titleLarge!.height,
    );
    expect(
      light.filledButtonTheme.style!.minimumSize!.resolve({})!.width.isFinite,
      isTrue,
    );
  });

  for (final theme in [AppTheme.lightTheme, AppTheme.darkTheme]) {
    test(
      '${theme.brightness} component fonts inherit the resolved SDK typography',
      () {
        expect(
          theme.chipTheme.labelStyle!.fontFamily,
          theme.textTheme.labelMedium!.fontFamily,
        );
        expect(
          theme.segmentedButtonTheme.style!.textStyle!.resolve({})!.fontFamily,
          theme.textTheme.labelLarge!.fontFamily,
        );
        expect(
          theme.filledButtonTheme.style!.textStyle!.resolve({})!.fontFamily,
          theme.textTheme.labelLarge!.fontFamily,
        );
        expect(
          theme.inputDecorationTheme.labelStyle!.fontFamily,
          theme.textTheme.bodyMedium!.fontFamily,
        );
      },
    );
    test(
      '${theme.brightness} functional foregrounds have readable contrast',
      () {
        final colors = theme.colorScheme;
        for (final pair in [
          (colors.onPrimary, colors.primary),
          (colors.onPrimaryContainer, colors.primaryContainer),
          (colors.onSurface, colors.surface),
          (colors.onSurfaceVariant, colors.surfaceContainer),
          (colors.onError, colors.error),
          (colors.onErrorContainer, colors.errorContainer),
        ]) {
          expect(contrast(pair.$1, pair.$2), greaterThanOrEqualTo(4.5));
        }
        expect(
          contrast(colors.outline, colors.surfaceContainer),
          greaterThanOrEqualTo(3),
        );
        for (final status in AppStatus.values) {
          final tone = theme.extension<AppSemanticColors>()!.status(status);
          expect(
            contrast(tone.foreground, tone.background),
            greaterThanOrEqualTo(4.5),
          );
        }
      },
    );

    test(
      '${theme.brightness} buttons distinguish disabled, focus and press',
      () {
        final style = theme.filledButtonTheme.style!;
        expect(
          style.foregroundColor!.resolve({WidgetState.disabled}),
          isNot(style.foregroundColor!.resolve({})),
        );
        expect(
          style.backgroundColor!.resolve({WidgetState.disabled}),
          isNot(style.backgroundColor!.resolve({})),
        );
        expect(
          style.overlayColor!.resolve({WidgetState.pressed})!.a,
          greaterThan(0),
        );
        expect(
          style.overlayColor!.resolve({WidgetState.focused})!.a,
          greaterThan(0),
        );
        expect(
          style.side!.resolve({WidgetState.focused})!.color,
          isNot(Colors.transparent),
        );
      },
    );
  }

  test(
    'semantic extension supports interpolation without modifying originals',
    () {
      final middle = AppSemanticColors.light.lerp(AppSemanticColors.dark, 0.5);
      expect(
        middle.error.foreground,
        Color.lerp(AppColors.lightError, AppColors.darkError, 0.5),
      );
      expect(
        AppSemanticColors.light.lerp(null, 0.5),
        same(AppSemanticColors.light),
      );
      final copy = middle.copyWith(info: AppSemanticColors.light.info);
      expect(copy.info, same(AppSemanticColors.light.info));
      expect(copy.warning, same(middle.warning));
    },
  );

  testWidgets('theme extension follows runtime brightness changes', (
    tester,
  ) async {
    AppSemanticColors? resolved;
    Widget host(ThemeData theme) => MaterialApp(
      theme: theme,
      home: Builder(
        builder: (context) {
          resolved = AppSemanticColors.of(context);
          return const SizedBox();
        },
      ),
    );
    await tester.pumpWidget(host(AppTheme.lightTheme));
    expect(resolved, AppSemanticColors.light);
    await tester.pumpWidget(host(AppTheme.darkTheme));
    await tester.pumpAndSettle();
    expect(resolved, AppSemanticColors.dark);
  });
}
