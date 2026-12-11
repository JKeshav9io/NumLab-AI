import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:numlab_frontend/core/error/failures.dart';
import 'package:numlab_frontend/core/theme/theme.dart';
import 'package:numlab_frontend/features/auth/presentation/bloc/bloc.dart';
import 'package:numlab_frontend/features/auth/presentation/screens/screens.dart';
import 'package:numlab_frontend/features/profile/presentation/profile_screen.dart';
import 'package:numlab_frontend/shared/widgets/widgets.dart';

import '../../support/phase_six_support.dart';

void main() {
  setUpAll(() async {
    const directory =
        'D:/Tools/Flutter/flutter/bin/cache/artifacts/material_fonts';
    for (final entry in {
      'Roboto': 'roboto-regular.ttf',
      'MaterialIcons': 'materialicons-regular.otf',
    }.entries) {
      final file = File('$directory/${entry.value}');
      if (file.existsSync()) {
        await (FontLoader(
          entry.key,
        )..addFont(file.readAsBytes().then(ByteData.sublistView))).load();
      }
    }
  });

  for (final dark in [false, true]) {
    testWidgets('wave paints visibly with safe text contrast dark=$dark', (
      tester,
    ) async {
      final theme = dark ? AppTheme.darkTheme : AppTheme.lightTheme;
      const capture = Key('wave-capture');
      var taps = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Center(
            child: RepaintBoundary(
              key: capture,
              child: ColoredBox(
                color: theme.colorScheme.surface,
                child: AppWaveBackground(
                  child: SizedBox(
                    width: 320,
                    height: 200,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => taps++,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.byType(AppWaveBackground));
      expect(taps, 1);
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(capture),
      );
      final image = (await tester.runAsync(boundary.toImage))!;
      final bytes = (await tester.runAsync(image.toByteData))!;
      var changed = 0;
      var minimumContrast = double.infinity;
      final surface = theme.colorScheme.surface.toARGB32();
      for (var i = 0; i < bytes.lengthInBytes; i += 4) {
        final color = Color.fromARGB(
          255,
          bytes.getUint8(i),
          bytes.getUint8(i + 1),
          bytes.getUint8(i + 2),
        );
        if (color.toARGB32() != surface) changed++;
        final foreground = theme.colorScheme.onSurfaceVariant
            .computeLuminance();
        final background = color.computeLuminance();
        minimumContrast = math.min(
          minimumContrast,
          (math.max(foreground, background) + 0.05) /
              (math.min(foreground, background) + 0.05),
        );
      }
      image.dispose();
      expect(changed, greaterThan(1000));
      expect(minimumContrast, greaterThanOrEqualTo(4.5));
      expect(tester.takeException(), isNull);
    });

    for (final narrow in [false, true]) {
      for (final page in ['signup', 'login', 'profile']) {
        testWidgets('$page wave dark=$dark narrow=$narrow', (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = narrow
              ? const Size(320, 568)
              : const Size(390, 900);
          addTearDown(tester.view.reset);
          final auth = PhaseSixAuthSource(
            AuthAuthenticated(user: phaseSixUser),
          );
          addTearDown(auth.close);
          final screen = switch (page) {
            'signup' => const RegisterScreen(),
            'login' => const LoginScreen(),
            _ => ProfileScreen(getHistoryRunsUseCase: PhaseSixHistoryUseCase()),
          };
          const capture = Key('screen-capture');
          await tester.pumpWidget(
            RepaintBoundary(
              key: capture,
              child: BlocProvider<AuthBloc>.value(
                value: auth,
                child: MaterialApp(
                  debugShowCheckedModeBanner: false,
                  theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
                  home: MediaQuery(
                    data: MediaQueryData(
                      textScaler: TextScaler.linear(narrow ? 1.3 : 1),
                    ),
                    child: screen,
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.byType(AppWaveBackground), findsWidgets);
          expect(tester.takeException(), isNull);
          if (const bool.fromEnvironment('CAPTURE_WAVES')) {
            final boundary = tester.renderObject<RenderRepaintBoundary>(
              find.byKey(capture),
            );
            final image = (await tester.runAsync(boundary.toImage))!;
            final bytes = await tester.runAsync(
              () => image.toByteData(format: ui.ImageByteFormat.png),
            );
            await tester.runAsync(() async {
              final file = File(
                '.dart_tool/home-stage-a/screenshots/$page-${dark ? 'dark' : 'light'}-${narrow ? '320-1.3x' : '390'}.png',
              );
              await file.parent.create(recursive: true);
              await file.writeAsBytes(bytes!.buffer.asUint8List());
            });
            image.dispose();
          }
          if (page != 'profile') {
            final field = find.byType(TextFormField).first;
            await tester.ensureVisible(field);
            await tester.tap(field);
            await tester.enterText(field, 'draft@example.com');
            await tester.pumpAndSettle();
            auth.change(
              const AuthError(failure: ServerFailure(message: 'Please retry')),
            );
            await tester.pumpAndSettle();
            expect(find.byType(AppWaveBackground), findsWidgets);
            expect(find.text('draft@example.com'), findsOneWidget);
            expect(auth.events, isEmpty);
            expect(tester.takeException(), isNull);
          }
        });
      }
    }
  }
}
