import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:numlab_frontend/app.dart';
import 'package:numlab_frontend/core/router/app_router.dart';
import 'package:numlab_frontend/features/auth/domain/entities/user.dart';
import 'package:numlab_frontend/features/auth/presentation/bloc/bloc.dart';
import 'package:numlab_frontend/features/history/domain/usecases/get_history_runs_use_case.dart';
import 'package:numlab_frontend/features/profile/domain/entities/profile_preferences.dart';
import 'package:numlab_frontend/features/profile/presentation/bloc/preferences_bloc.dart';
import 'package:numlab_frontend/injection_container.dart';

import '../../../support/phase_six_support.dart';
import '../../../support/sdk_fonts.dart';
import 'bloc/preferences_bloc_test.dart';

void main() {
  setUpAll(() => loadSdkFonts(includeWeightVariants: true));

  final pages = {
    'profile': AppRoutes.profile,
    'account': AppRoutes.accountInformation,
    'edit-name': AppRoutes.editName,
    'preferences': AppRoutes.preferences,
    'help': AppRoutes.help,
    'about': AppRoutes.about,
  };
  for (final dark in [false, true]) {
    for (final large in [false, true]) {
      for (final page in pages.entries) {
        testWidgets('${page.key} production composition dark=$dark large=$large', (
          tester,
        ) async {
          await tester.binding.setSurfaceSize(
            large ? const Size(320, 568) : const Size(390, 900),
          );
          addTearDown(() => tester.binding.setSurfaceSize(null));
          tester.platformDispatcher.textScaleFactorTestValue = large ? 3 : 1;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          if (large && page.key == 'edit-name') {
            tester.view.viewInsets = const FakeViewPadding(bottom: 160);
            addTearDown(tester.view.resetViewInsets);
          }
          final user = User(
            id: 'visual-fixture',
            email: 'ada@example.com',
            emailVerified: false,
            createdAt: DateTime.utc(2026, 10, 12),
            name: large
                ? 'A long profile name that remains readable across the application'
                : 'Ada Lovelace',
          );
          final source = PhaseSixAuthSource(AuthAuthenticated(user: user));
          final repository = MemoryPreferencesRepository()
            ..value = ProfilePreferences(
              theme: dark ? ThemePreference.dark : ThemePreference.light,
            );
          final prefs = PreferencesBloc(repository: repository);
          late AppRouter router;
          await tester.runAsync(() async {
            await sl.reset();
          });
          sl
            ..registerSingleton<AuthBloc>(source)
            ..registerSingleton<GetHistoryRunsUseCase>(PhaseSixHistoryUseCase())
            ..registerSingleton<PreferencesBloc>(prefs);
          router = AppRouter(authBloc: source, initialLocation: page.value);
          sl.registerSingleton<AppRouter>(router);
          final ready = prefs.stream.firstWhere((state) => !state.loading);
          prefs.add(const PreferencesRestored());
          await ready;
          addTearDown(() async {
            await tester.pumpWidget(const SizedBox.shrink());
            router.dispose();
            await tester.runAsync(() async {
              await prefs.close();
              await source.close();
              await sl.reset();
            });
          });
          final capture = GlobalKey();
          await tester.pumpWidget(
            RepaintBoundary(key: capture, child: const NumLabApp()),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          if (!large &&
              const bool.fromEnvironment('CAPTURE_PROFILE_EVIDENCE')) {
            await tester.runAsync(() async {
              final boundary =
                  capture.currentContext!.findRenderObject()!
                      as RenderRepaintBoundary;
              final image = await boundary.toImage(pixelRatio: 2);
              final bytes = await image.toByteData(
                format: ui.ImageByteFormat.png,
              );
              final file = File(
                '../.planning/phases/01-profile-and-preferences/execution/renders/${page.key}-${dark ? 'dark' : 'light'}.png',
              );
              await file.parent.create(recursive: true);
              await file.writeAsBytes(bytes!.buffer.asUint8List());
              image.dispose();
            });
          }
          if (page.key == 'help' || page.key == 'about') {
            final before =
                router.router.routerDelegate.currentConfiguration.uri;
            final label = find.text(
              page.key == 'help' ? 'FAQs' : 'Privacy Policy',
            );
            await tester.scrollUntilVisible(
              label,
              200,
              scrollable: find
                  .descendant(
                    of: find.byType(ListView),
                    matching: find.byType(Scrollable),
                  )
                  .first,
            );
            await tester.pumpAndSettle();
            expect(find.text('Coming soon'), findsWidgets);
            final visible = tester
                .getRect(label)
                .intersect(tester.getRect(find.byType(ListView)));
            expect(visible.isEmpty, isFalse);
            await tester.tapAt(visible.center);
            await tester.pumpAndSettle();
            expect(
              router.router.routerDelegate.currentConfiguration.uri,
              before,
            );
            expect(source.events, isEmpty);
          }
          if (large && page.key == 'edit-name') {
            await tester.enterText(find.byType(TextFormField), 'A new draft');
            await tester.pump();
            await tester.ensureVisible(find.byKey(const Key('edit_name_save')));
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
          }
        });
      }
    }
  }
}
